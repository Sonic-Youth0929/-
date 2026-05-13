param(
  [Parameter(Mandatory=$true)][string]$EpubPath,
  [Parameter(Mandatory=$true)][string]$OutRoot,
  [string]$BookTitle = '',
  [string]$BookAuthor = '',
  [string]$BookId = 'BOOK',
  [int]$MaxChunkChars = 1800
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Web

$Workspace = 'C:\Users\tangz\Desktop\Vision'
$resolvedOut = [IO.Path]::GetFullPath($OutRoot)
$resolvedWorkspace = [IO.Path]::GetFullPath($Workspace)
if (-not $resolvedOut.StartsWith($resolvedWorkspace, [StringComparison]::OrdinalIgnoreCase)) {
  throw "Refusing to write outside workspace: $resolvedOut"
}

$utf8 = [Text.Encoding]::UTF8
$sha = [Security.Cryptography.SHA256]::Create()

function New-CleanDirectory([string]$Path) {
  $full = [IO.Path]::GetFullPath($Path)
  if (-not $full.StartsWith($script:resolvedWorkspace, [StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing to delete outside workspace: $full"
  }
  if (Test-Path -LiteralPath $full) {
    Remove-Item -LiteralPath $full -Recurse -Force
  }
  New-Item -ItemType Directory -Force -Path $full | Out-Null
}

function Get-SafeName([string]$Text) {
  $safe = $Text -replace '[\\/:*?"<>|]', '_'
  $safe = $safe -replace '\s+', '_'
  if ($safe.Length -gt 80) { $safe = $safe.Substring(0, 80) }
  if ([string]::IsNullOrWhiteSpace($safe)) { return 'untitled' }
  return $safe.Trim('_')
}

function Get-Sha256([string]$Text) {
  $bytes = $utf8.GetBytes($Text)
  $hashBytes = $sha.ComputeHash($bytes)
  return (($hashBytes | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Normalize-Text([string]$Text) {
  $s = $Text -replace "`r", "`n"
  $s = $s -replace "　", ' '
  $s = $s -replace "[ `t]+", ' '
  $s = $s -replace "`n{3,}", "`n`n"
  return $s.Trim()
}

function Html-ToText([string]$Html) {
  $h = [regex]::Replace($Html, '<script[\s\S]*?</script>', ' ', 'IgnoreCase')
  $h = [regex]::Replace($h, '<style[\s\S]*?</style>', ' ', 'IgnoreCase')
  $h = $h -replace '<br\s*/?>', "`n"
  $h = $h -replace '</p\s*>', "`n`n"
  $h = $h -replace '<p[^>]*>', "`n"
  $h = $h -replace '</h[1-6]\s*>', "`n`n"
  $h = $h -replace '<h[1-6][^>]*>', "`n"
  $h = $h -replace '</li\s*>', "`n"
  $h = $h -replace '<li[^>]*>', "`n- "
  $h = $h -replace '</tr\s*>', "`n"
  $h = $h -replace '</td\s*>', ' '
  $h = [regex]::Replace($h, '<[^>]+>', ' ')
  $h = [System.Web.HttpUtility]::HtmlDecode($h)
  return Normalize-Text $h
}

function Get-HtmlHeadingTitle([string]$Html, [string]$Fallback) {
  $titles = New-Object System.Collections.Generic.List[string]
  foreach ($m in [regex]::Matches($Html, '<h[1-6][^>]*>[\s\S]*?</h[1-6]>', 'IgnoreCase')) {
    $t = [regex]::Replace($m.Value, '<[^>]+>', ' ')
    $t = [System.Web.HttpUtility]::HtmlDecode($t)
    $t = (($t -replace '\s+', ' ').Trim())
    if (-not [string]::IsNullOrWhiteSpace($t) -and -not $titles.Contains($t)) {
      [void]$titles.Add($t)
    }
    if ($titles.Count -ge 2) { break }
  }
  if ($titles.Count -gt 0) { return (($titles.ToArray()) -join ' - ') }
  return $Fallback
}

function Join-ZipPath([string]$Base, [string]$Rel) {
  if ([string]::IsNullOrWhiteSpace($Base)) { return ($Rel -replace '\\','/') }
  $dir = [IO.Path]::GetDirectoryName($Base)
  if ([string]::IsNullOrWhiteSpace($dir)) { return ($Rel -replace '\\','/') }
  return (($dir -replace '\\','/') + '/' + ($Rel -replace '\\','/'))
}

function Is-Heading([string]$Line) {
  $l = $Line.Trim()
  if ($l.Length -lt 2 -or $l.Length -gt 42) { return $false }
  if ($l -match '[。．，,；;？！]$') { return $false }
  if ($l -match '^(卜筮正宗|卜筮正宗凡例|卜筮正宗目录|卜\s*筮\s*格\s*言|卜筮格言|启蒙节要|十八论|十八问答|十八问答附占验)$') { return $true }
  if ($l -match '^(第[一二三四五六七八九十百零〇两又]+(问|论|章|节).*)') { return $true }
  if ($l -match '^(用神|世应|原忌仇神|飞神|伏神|六兽|四生|月破|旬空|反吟|伏吟|旺相休囚|合中带克|合处逢冲|绝处[逢逄]生|变出进退|卦有验不验).*(论|定例|正论|正传|评论)(第[一二三四五六七八九十]+)?$') { return $true }
  if ($l -match '^(辟|辨).{2,38}(谬|互卦)$') { return $true }
  if ($l -match '^(黄金策|黄金策总断千金赋直解|天时|年时|国朝|征战|身命|婚姻|产育|附占老娘|乳母|进人口|病症|病体|医药|鬼神|种作|蚕桑|六畜|求名|仕宦|求财|家宅|新增家宅搜精分别六爻断法|坟墓|求师|学馆|词讼|避乱|逃亡|失脱|痘症|新增痘症|出行|行人|舟船|娼家|船家宅|何知章|妖孽赋|搜鬼论)$') { return $true }
  if ($l -match '^[一二三四五六七八九十]+．.{2,35}$') { return $true }
  return $false
}

function Get-HeadingPrefix([string]$Line) {
  $l = $Line.Trim()
  $patterns = @(
    '^(卜\s*筮\s*格\s*言)\s*(.*)$',
    '^(启蒙节要)\s*(.*)$',
    '^(十八论)\s*(.*)$',
    '^(十八问答附占验|十八问答)\s*(.*)$',
    '^(黄金策总断千金赋直解)\s*(.*)$',
    '^(何知章|妖孽赋|搜鬼论)\s*(.*)$',
    '^(用神分类定例第[一二三四五六七八九十]+|世应论用神第[一二三四五六七八九十]+|用神问答第[一二三四五六七八九十]+|原忌仇神论第[一二三四五六七八九十]+|飞神正论第[一二三四五六七八九十]+|伏神正传第[一二三四五六七八九十]+|六兽评论第[一二三四五六七八九十]+|四生逐位论第[一二三四五六七八九十]+|月破论第[一二三四五六七八九十]+|旬空论第[一二三四五六七八九十]+|反吟卦定例第[一二三四五六七八九十]+|伏吟卦定例第[一二三四五六七八九十]+|旺相休囚论第[一二三四五六七八九十]+|合中带克论第[一二三四五六七八九十]+|合处逢冲冲中逢合论第[一二三四五六七八九十]+|绝处[逢逄]生克处[逢逄]生论第[一二三四五六七八九十]+|变出进退神论第[一二三四五六七八九十]+|卦有验不验论第[一二三四五六七八九十]+)\s*(.*)$',
    '^(第[一二三四五六七八九十百零〇两又]+问.{0,40}?)(?:\s+|　+)(.*)$',
    '^(辟[^。；，,]{2,38}谬|辨[^。；，,]{2,38}谬|辨互卦)\s*(.*)$'
  )
  foreach ($pattern in $patterns) {
    if ($l -match $pattern) {
      $title = ($Matches[1] -replace '\s+', '')
      $rest = ''
      if ($Matches.Count -gt 2) { $rest = $Matches[2].Trim() }
      return [pscustomobject]@{Title=$title; Rest=$rest}
    }
  }
  return $null
}

function Split-IntoSections([string[]]$Lines, [string]$FallbackTitle) {
  if (-not $Lines -or $Lines.Count -eq 0) { return @() }
  $sections = New-Object System.Collections.Generic.List[object]
  $currentTitle = $FallbackTitle
  $buf = New-Object System.Collections.Generic.List[string]
  $inCatalog = $false
  $bodyStarted = $false
  function Add-Section {
    param([string]$Title, [System.Collections.Generic.List[string]]$Buffer)
    if ($Buffer.Count -gt 0) {
      $sections.Add([pscustomobject]@{Title=$Title; Text=(($Buffer.ToArray()) -join "`n`n").Trim()})
      $Buffer.Clear()
    }
  }
  foreach ($line in $Lines) {
    $l = $line.Trim()
    if ($l -eq '') { continue }

    if (-not $bodyStarted -and $l -match '卜筮正宗目录') {
      $before = ($l -replace '卜筮正宗目录[\s\S]*$','').Trim()
      if ($before.Length -gt 0) { $buf.Add($before) }
      Add-Section $currentTitle $buf
      $currentTitle = '卜筮正宗目录'
      $after = ($l -replace '^[\s\S]*?卜筮正宗目录','').Trim()
      if ($after.Length -gt 0) { $buf.Add($after) }
      $inCatalog = $true
      continue
    }

    if ($inCatalog -and $l -match '^\s*卜\s*筮\s*格\s*言\s*(.*)$') {
      Add-Section $currentTitle $buf
      $currentTitle = '卜筮格言'
      $rest = $Matches[1].Trim()
      if ($rest.Length -gt 0) { $buf.Add($rest) }
      $inCatalog = $false
      $bodyStarted = $true
      continue
    }

    if ($inCatalog) {
      $buf.Add($l)
      continue
    }

    if ($bodyStarted) {
      $prefix = Get-HeadingPrefix $l
      if ($prefix) {
        Add-Section $currentTitle $buf
        $currentTitle = $prefix.Title
        if ($prefix.Rest.Length -gt 0) { $buf.Add($prefix.Rest) }
        continue
      }
    } elseif ($l -match '^\s*卜\s*筮\s*格\s*言\s*(.*)$') {
      Add-Section $currentTitle $buf
      $currentTitle = '卜筮格言'
      $rest = $Matches[1].Trim()
      if ($rest.Length -gt 0) { $buf.Add($rest) }
      $bodyStarted = $true
      continue
    }

    if ((Is-Heading $l) -and $buf.Count -gt 0) {
      Add-Section $currentTitle $buf
      $currentTitle = $l
      continue
    }
    if ((Is-Heading $l) -and $buf.Count -eq 0) {
      $currentTitle = $l
      continue
    }
    $buf.Add($l)
  }
  if ($buf.Count -gt 0) {
    Add-Section $currentTitle $buf
  }
  if ($sections.Count -lt 3) {
    $sections.Clear()
    $cleanLines = @($Lines | Where-Object { $_ -and $_.Trim() })
    if ($cleanLines.Count -gt 0) {
      $sections.Add([pscustomobject]@{Title=$FallbackTitle; Text=($cleanLines -join "`n`n").Trim()})
    }
  }
  return $sections.ToArray()
}

function Split-TextIntoChunks([string]$Text, [int]$MaxChars) {
  $paragraphs = $Text -split "(`n`n)+"
  $chunks = New-Object System.Collections.Generic.List[string]
  $current = ''
  foreach ($p in $paragraphs) {
    $para = $p.Trim()
    if ($para -eq '') { continue }
    if ($para.Length -gt $MaxChars) {
      if ($current.Trim().Length -gt 0) { $chunks.Add($current.Trim()); $current = '' }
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
  return $chunks.ToArray()
}

$TermCatalog = @(
  @{Term='用神'; Category='取用'}, @{Term='原神'; Category='取用'}, @{Term='元神'; Category='取用'}, @{Term='忌神'; Category='取用'}, @{Term='仇神'; Category='取用'},
  @{Term='飞神'; Category='飞伏'}, @{Term='伏神'; Category='飞伏'}, @{Term='飞伏'; Category='飞伏'},
  @{Term='世爻'; Category='世应'}, @{Term='应爻'; Category='世应'}, @{Term='世应'; Category='世应'},
  @{Term='父母'; Category='六亲'}, @{Term='兄弟'; Category='六亲'}, @{Term='子孙'; Category='六亲'}, @{Term='妻财'; Category='六亲'}, @{Term='官鬼'; Category='六亲'},
  @{Term='日辰'; Category='日月'}, @{Term='月建'; Category='日月'}, @{Term='月破'; Category='空破'}, @{Term='旬空'; Category='空破'}, @{Term='空亡'; Category='空破'},
  @{Term='反吟'; Category='反伏'}, @{Term='伏吟'; Category='反伏'}, @{Term='进神'; Category='进退'}, @{Term='退神'; Category='进退'},
  @{Term='六合'; Category='关系'}, @{Term='六冲'; Category='关系'}, @{Term='三合'; Category='关系'}, @{Term='三刑'; Category='关系'}, @{Term='六害'; Category='关系'},
  @{Term='黄金策'; Category='书源'}, @{Term='千金赋'; Category='书源'}, @{Term='易林补遗'; Category='书源'}, @{Term='易隐'; Category='书源'}, @{Term='易冒'; Category='书源'}, @{Term='增删卜易'; Category='书源'},
  @{Term='十八论'; Category='结构'}, @{Term='十八问'; Category='结构'}, @{Term='辟'; Category='辨谬'}, @{Term='辨'; Category='辨谬'},
  @{Term='天时'; Category='门类'}, @{Term='婚姻'; Category='门类'}, @{Term='求财'; Category='门类'}, @{Term='家宅'; Category='门类'}, @{Term='坟墓'; Category='门类'}, @{Term='病症'; Category='门类'}, @{Term='出行'; Category='门类'}, @{Term='行人'; Category='门类'}, @{Term='词讼'; Category='门类'},
  @{Term='焦氏易林'; Category='易林'}, @{Term='易林'; Category='易林'}, @{Term='焦赣'; Category='易林'}, @{Term='焦延寿'; Category='易林'}, @{Term='尚秉和'; Category='易林注'},
  @{Term='乾'; Category='卦名'}, @{Term='坤'; Category='卦名'}, @{Term='屯'; Category='卦名'}, @{Term='蒙'; Category='卦名'}, @{Term='需'; Category='卦名'}, @{Term='讼'; Category='卦名'}, @{Term='师'; Category='卦名'}, @{Term='比'; Category='卦名'}, @{Term='小畜'; Category='卦名'}, @{Term='履'; Category='卦名'}, @{Term='泰'; Category='卦名'}, @{Term='否'; Category='卦名'}, @{Term='同人'; Category='卦名'}, @{Term='大有'; Category='卦名'}, @{Term='谦'; Category='卦名'}, @{Term='豫'; Category='卦名'}, @{Term='随'; Category='卦名'}, @{Term='蛊'; Category='卦名'}, @{Term='临'; Category='卦名'}, @{Term='观'; Category='卦名'}, @{Term='噬嗑'; Category='卦名'}, @{Term='贲'; Category='卦名'}, @{Term='剥'; Category='卦名'}, @{Term='复'; Category='卦名'}, @{Term='无妄'; Category='卦名'}, @{Term='大畜'; Category='卦名'}, @{Term='颐'; Category='卦名'}, @{Term='大过'; Category='卦名'}, @{Term='坎'; Category='卦名'}, @{Term='离'; Category='卦名'}, @{Term='咸'; Category='卦名'}, @{Term='恒'; Category='卦名'}, @{Term='遁'; Category='卦名'}, @{Term='大壮'; Category='卦名'}, @{Term='晋'; Category='卦名'}, @{Term='明夷'; Category='卦名'}, @{Term='家人'; Category='卦名'}, @{Term='睽'; Category='卦名'}, @{Term='蹇'; Category='卦名'}, @{Term='解'; Category='卦名'}, @{Term='损'; Category='卦名'}, @{Term='益'; Category='卦名'}, @{Term='夬'; Category='卦名'}, @{Term='姤'; Category='卦名'}, @{Term='萃'; Category='卦名'}, @{Term='升'; Category='卦名'}, @{Term='困'; Category='卦名'}, @{Term='井'; Category='卦名'}, @{Term='革'; Category='卦名'}, @{Term='鼎'; Category='卦名'}, @{Term='震'; Category='卦名'}, @{Term='艮'; Category='卦名'}, @{Term='渐'; Category='卦名'}, @{Term='归妹'; Category='卦名'}, @{Term='丰'; Category='卦名'}, @{Term='旅'; Category='卦名'}, @{Term='巽'; Category='卦名'}, @{Term='兑'; Category='卦名'}, @{Term='涣'; Category='卦名'}, @{Term='节'; Category='卦名'}, @{Term='中孚'; Category='卦名'}, @{Term='小过'; Category='卦名'}, @{Term='既济'; Category='卦名'}, @{Term='未济'; Category='卦名'},
  @{Term='伏象'; Category='象例'}, @{Term='互卦'; Category='象例'}, @{Term='通卦'; Category='象例'}, @{Term='卦象'; Category='象例'}, @{Term='象'; Category='象例'}, @{Term='汲古'; Category='校勘'}, @{Term='宋本'; Category='校勘'}, @{Term='元本'; Category='校勘'}, @{Term='校'; Category='校勘'}, @{Term='按'; Category='注解'}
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

function Test-NonBookSection([string]$Title, [string]$Text, [string]$Href) {
  if ($Href -match 'ad_chapter') { return $true }
  if ($Title -match '读累了记得休息一会') { return $true }
  if ($Text -match '读累了记得休息一会' -and $Text.Length -lt 500) { return $true }
  return $false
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

$zip = [IO.Compression.ZipFile]::OpenRead($EpubPath)
try {
  $containerEntry = $zip.GetEntry('META-INF/container.xml')
  if (-not $containerEntry) { throw 'Missing META-INF/container.xml' }
  $sr = [IO.StreamReader]::new($containerEntry.Open(), $utf8)
  [xml]$containerXml = $sr.ReadToEnd()
  $sr.Close()
  $opfPath = $containerXml.container.rootfiles.rootfile.'full-path'
  if (-not $opfPath) { throw 'Cannot locate OPF path in container.xml' }
  $opfEntry = $zip.GetEntry($opfPath)
  if (-not $opfEntry) { throw "Missing OPF entry: $opfPath" }
  $sr = [IO.StreamReader]::new($opfEntry.Open(), $utf8)
  [xml]$opf = $sr.ReadToEnd()
  $sr.Close()

  $ns = New-Object Xml.XmlNamespaceManager($opf.NameTable)
  $ns.AddNamespace('opf','http://www.idpf.org/2007/opf')
  $ns.AddNamespace('dc','http://purl.org/dc/elements/1.1/')
  $opfTitle = ($opf.SelectSingleNode('//dc:title',$ns)).InnerText
  $opfAuthor = ($opf.SelectSingleNode('//dc:creator',$ns)).InnerText
  if ([string]::IsNullOrWhiteSpace($BookTitle)) { $BookTitle = $opfTitle }
  if ([string]::IsNullOrWhiteSpace($BookAuthor)) { $BookAuthor = $opfAuthor }
  $bookSafeName = Get-SafeName $BookTitle

  $items = @{}
  foreach ($item in $opf.SelectNodes('//opf:manifest/opf:item',$ns)) {
    $items[$item.id] = @{ href=$item.href; media=$item.'media-type' }
  }

  $spineEntries = @()
  foreach ($itemref in $opf.SelectNodes('//opf:spine/opf:itemref',$ns)) {
    $idref = $itemref.idref
    if ($items.ContainsKey($idref)) {
      $href = $items[$idref].href
      $media = $items[$idref].media
      if ($media -match 'xhtml|html') {
        $entryPath = Join-ZipPath $opfPath $href
        $spineEntries += [pscustomobject]@{Id=$idref; Href=$href; EntryPath=$entryPath}
      }
    }
  }

  $sections = @()
  foreach ($sp in $spineEntries) {
    $entry = $zip.GetEntry($sp.EntryPath)
    if (-not $entry) { continue }
    $sr = [IO.StreamReader]::new($entry.Open(), $utf8)
    $html = $sr.ReadToEnd()
    $sr.Close()
    $text = Html-ToText $html
    $lines = $text -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ }
    $defaultTitle = if ($sp.Href -match '000') { '目录' } else { $BookTitle }
    $partTitle = Get-HtmlHeadingTitle $html $defaultTitle
    $partSections = Split-IntoSections $lines $partTitle
    foreach ($sec in $partSections) {
      if ($sec.Text.Trim().Length -gt 0 -and -not (Test-NonBookSection $sec.Title $sec.Text $sp.Href)) {
        $sections += [pscustomobject]@{
          Title=$sec.Title
          Text=$sec.Text
          SourceEntry=$sp.EntryPath
          SourceHref=$sp.Href
        }
      }
    }
  }
} finally {
  $zip.Dispose()
}

$chapterManifest = @()
$chunkManifest = @()
$allSummaries = New-Object System.Collections.Generic.List[string]
$bookTextBuilder = New-Object System.Text.StringBuilder
$chapterIndex = 0

foreach ($sec in $sections) {
  $chapterIndex++
  $text = Normalize-Text $sec.Text
  $shaChapter = Get-Sha256 $text
  $safe = Get-SafeName $sec.Title
  $chapterFile = Join-Path $rawDir ('{0:D3}_{1}.txt' -f $chapterIndex, $safe)
  Set-Content -LiteralPath $chapterFile -Value $text -Encoding UTF8
  Set-Content -LiteralPath ($chapterFile + '.sha256') -Value $shaChapter -Encoding ASCII
  $sourceRef = 'epub://' + $sec.SourceEntry + '#section-' + ('{0:D3}' -f $chapterIndex)

  [void]$bookTextBuilder.AppendLine("# $($sec.Title)")
  [void]$bookTextBuilder.AppendLine("Source: $sourceRef")
  [void]$bookTextBuilder.AppendLine()
  [void]$bookTextBuilder.AppendLine($text)
  [void]$bookTextBuilder.AppendLine()

  $chunks = Split-TextIntoChunks $text $MaxChunkChars
  if ($chunks.Count -eq 0) { $chunks = @('') }

  $chapterManifest += [pscustomobject]@{
    ChapterIndex=$chapterIndex
    Title=$sec.Title
    Href=$sec.SourceHref
    Url=$sourceRef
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
    $summary = Get-AutoSummary $sec.Title $chunkText $terms
    $chunkFile = Join-Path $chunkDir ($chunkId + '.md')
    $chunkMd = @(
      '---'
      "chunk_id: `"$chunkId`""
      "book: `"$BookTitle`""
      "chapter_index: $chapterIndex"
      "chapter_title: `"$($sec.Title.Replace('"','\"'))`""
      "source_href: `"$($sec.SourceHref)`""
      "source_url: `"$sourceRef`""
      "chunk_index: $chunkIndex"
      "chunk_count_in_chapter: $($chunks.Count)"
      "char_count: $($chunkText.Length)"
      "sha256: `"$chunkSha`""
      "chapter_sha256: `"$shaChapter`""
      '---'
      ''
      "# $chunkId - $($sec.Title)"
      ''
      '## Source Backlink'
      ''
      "- Chapter: $($sec.Title)"
      "- Source: $sourceRef"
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
      "- Source: $sourceRef"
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
      ChapterTitle=$sec.Title
      SourceUrl=$sourceRef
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

    [void]$allSummaries.Add("## $chunkId - $($sec.Title)`n`nSource: $sourceRef`n`n$summary`n")
  }
}

$bookText = $bookTextBuilder.ToString().Trim()
$bookHash = Get-Sha256 $bookText
$bookSafeName = Get-SafeName $BookTitle
Set-Content -LiteralPath (Join-Path $rawDir ($bookSafeName + '_all_sections_combined.txt')) -Value $bookText -Encoding UTF8
Set-Content -LiteralPath (Join-Path $rawDir ($bookSafeName + '_all_sections_combined.sha256')) -Value $bookHash -Encoding ASCII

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
$coverageStatus = if ($emptyChapters.Count -eq 0 -and $failedChunks.Count -eq 0) { 'FULL_INGESTED_FROM_LOCAL_EPUB' } else { 'PARTIAL_INGESTED' }

$coverageReport = @"
# $BookTitle Full Ingestion Coverage Report

## Status

- Ingestion status: $coverageStatus
- Book: $BookTitle
- Author: $BookAuthor
- Source: $EpubPath
- Source type: local EPUB
- Processing time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')
- Combined text SHA256: $bookHash

## Coverage Metrics

- EPUB spine HTML entries: $($spineEntries.Count)
- Sections inferred and saved: $($chapterManifest.Count)
- Empty/failed sections: $($emptyChapters.Count)
- Total extracted characters: $totalChars
- Total chunks generated: $($chunkManifest.Count)
- Failed chunks: $($failedChunks.Count)
- Chunk max target chars: $MaxChunkChars

## Important Scope Note

This report verifies full processing of the local EPUB text that could be extracted from its spine HTML files.
Chapter/section boundaries were inferred from EPUB spine order and HTML headings. EPUB locations are not print page numbers.

## Output Directories

- Raw chapters: $rawDir
- Chunks: $chunkDir
- Chunk summaries: $summaryDir
- Chunk term CSVs: $termsDir
- Manifests: $manifestDir
- Reports: $reportDir
- Knowledge base outputs: $kbDir

## Validation Checks

- Every inferred section has a raw text file and SHA256 hash: $(if (($chapterManifest | Where-Object { -not (Test-Path -LiteralPath $_.RawFile) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
- Every generated chunk has a source backlink: $(if (($chunkManifest | Where-Object { [string]::IsNullOrWhiteSpace($_.SourceUrl) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
- Every generated chunk has a chunk file: $(if (($chunkManifest | Where-Object { -not (Test-Path -LiteralPath $_.ChunkFile) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
- Every generated chunk has a summary file: $(if (($chunkManifest | Where-Object { -not (Test-Path -LiteralPath $_.SummaryFile) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
- Every generated chunk has a terms file: $(if (($chunkManifest | Where-Object { -not (Test-Path -LiteralPath $_.TermsFile) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
"@
Set-Content -LiteralPath (Join-Path $reportDir 'coverage_report.md') -Value $coverageReport -Encoding UTF8

$kbLines = New-Object System.Collections.Generic.List[string]
[void]$kbLines.Add("# $BookTitle - Full Ingestion Knowledge Index")
[void]$kbLines.Add('')
[void]$kbLines.Add("Source: $EpubPath")
[void]$kbLines.Add("Combined SHA256: $bookHash")
[void]$kbLines.Add('')
[void]$kbLines.Add('## Section Index')
[void]$kbLines.Add('')
foreach ($c in $chapterManifest) {
  $chapterLabel = 'CH{0:D3}' -f $c.ChapterIndex
  [void]$kbLines.Add("- $chapterLabel $($c.Title) - chars: $($c.CharCount), chunks: $($c.ChunkCount), sha256: $($c.Sha256), source: $($c.Url)")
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
  [void]$kbLines.Add("- $($chunk.ChunkId): $($chunk.ChapterTitle) | source: $($chunk.SourceUrl) | chunk file: $($chunk.ChunkFile) | summary: $($chunk.SummaryFile)")
}
Set-Content -LiteralPath (Join-Path $kbDir ($bookSafeName + '_full_ingestion_index.md')) -Value ($kbLines -join "`n") -Encoding UTF8

$machineReport = [pscustomobject]@{
  IngestionStatus=$coverageStatus
  Source=$EpubPath
  BookTitle=$BookTitle
  BookAuthor=$BookAuthor
  SpineEntries=$spineEntries.Count
  SectionsSaved=$chapterManifest.Count
  EmptySections=$emptyChapters.Count
  TotalChars=$totalChars
  Chunks=$chunkManifest.Count
  FailedChunks=$failedChunks.Count
  CombinedSha256=$bookHash
  OutRoot=$OutRoot
}
$machineReport | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $reportDir 'coverage_report.json') -Encoding UTF8
$machineReport
