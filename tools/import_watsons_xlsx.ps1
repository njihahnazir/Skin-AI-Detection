<#
.SYNOPSIS
  Merges SkinAI's Watsons Malaysia Excel dataset (.xlsx) into
  assets/data/skinai_watsons_catalog_v1.json while preserving existing
  verified COSMILE records and deduplicating cleanly.

.USAGE
  powershell -ExecutionPolicy Bypass -File .\tools\import_watsons_xlsx.ps1
  powershell -ExecutionPolicy Bypass -File .\tools\import_watsons_xlsx.ps1 -XlsxPath "C:\path\to\updated.xlsx"
#>
param(
  [string]$XlsxPath = "$PSScriptRoot\Dataset_Product_Watsons_CLEAN_FINAL.xlsx",
  [string]$CatalogPath = "$PSScriptRoot\..\assets\data\skinai_watsons_catalog_v1.json"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if (-not (Test-Path $XlsxPath)) {
  throw "Excel file not found: $XlsxPath"
}
if (-not (Test-Path $CatalogPath)) {
  throw "Existing catalog JSON not found: $CatalogPath"
}

Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-ColIndex([string]$ref) {
  $col = ($ref -replace '[0-9]', '')
  $idx = 0
  foreach ($ch in $col.ToCharArray()) {
    $idx = $idx * 26 + ([int]$ch - [int][char]'A' + 1)
  }
  return $idx - 1
}

function Normalize-Brand([string]$b) {
  if (-not $b) { return "" }
  $t = $b.Trim()
  switch -Regex ($t.ToLower()) {
    '^la roche[\s-]*posay$' { return 'LA ROCHE-POSAY' }
    '^hada\s*labo$'         { return 'HADA LABO' }
    '^cerave$'              { return 'CERAVE' }
    '^skintific$'           { return 'SKINTIFIC' }
    '^medicube$'            { return 'MEDICUBE' }
    '^simple$'              { return 'SIMPLE' }
    '^glad2glow$'           { return 'GLAD2GLOW' }
    '^the\s*raw\.?$'        { return 'THE RAW.' }
    default                 { return $t.ToUpper() }
  }
}

function Parse-Prices([string]$raw) {
  if (-not $raw) { return @{ current = $null; regular = $null } }
  $s = $raw.Trim()
  if ($s -match 'semak|tba|n/a|pending') {
    return @{ current = $null; regular = $null }
  }
  # Pattern: "RM 90.20 (Promo: RM 76.67)"
  if ($s -match 'RM\s*([0-9]+(?:\.[0-9]+)?).*Promo[:\s]*RM\s*([0-9]+(?:\.[0-9]+)?)') {
    return @{
      regular = [math]::Round([double]$matches[1], 2)
      current = [math]::Round([double]$matches[2], 2)
    }
  }
  # Pattern: single number or "RM 45.90"
  if ($s -match '([0-9]+(?:\.[0-9]+)?)') {
    $val = [math]::Round([double]$matches[1], 2)
    return @{ current = $val; regular = $val }
  }
  return @{ current = $null; regular = $null }
}

function Extract-Size([string]$name) {
  if (-not $name) { return "" }
  $m = [regex]::Match($name, '(?i)(\d+(?:\.\d+)?\s*(?:ml|g|mg|oz|l|pcs|sheets|pads|''s|s)\b)')
  if ($m.Success) {
    return ($m.Groups[1].Value -replace '\s+', '')
  }
  return ""
}

function Normalize-Category([string]$cat) {
  if (-not $cat) { return "Skincare" }
  $c = $cat.Trim() -replace '(?i)moisturizer', 'Moisturiser'
  return $c
}

function Is-FacialProduct([string]$name, [string]$cat) {
  $v = ("$name $cat").ToLower()
  if ($v -match 'body lotion|body wash|body cream|hand cream|foot cream|lip balm|lip care|lip oil|lip serum|deodorant|shampoo|conditioner|body scrub|body mist') {
    return $false
  }
  return $true
}

function Is-SkuGarbage([string]$txt) {
  if (-not $txt) { return $true }
  $t = $txt.Trim()
  if ($t.Length -lt 12) { return $true }
  # Watsons SKU code leak like "HADA OIL CTRL FOAM W. 160ML" or "SIM KTS FOAM FC WSH 150ML"
  if (($t -notmatch ',') -and ($t -ceq $t.ToUpper()) -and ($t.Length -lt 65)) {
    return $true
  }
  return $false
}

function Split-InciList([string]$raw) {
  if (-not $raw) { return @() }
  $clean = $raw.Trim()
  $clean = $clean -replace '(?i)^(full\s*)?ingredients\s*:\s*', ''
  # Split on commas or semicolons outside parentheses
  $items = New-Object System.Collections.Generic.List[string]
  $sb = New-Object System.Text.StringBuilder
  $depth = 0
  foreach ($ch in $clean.ToCharArray()) {
    if ($ch -eq '(' -or $ch -eq '[') { $depth++ }
    elseif (($ch -eq ')' -or $ch -eq ']') -and $depth -gt 0) { $depth-- }
    if (($ch -eq ',' -or $ch -eq ';') -and $depth -eq 0) {
      $token = $sb.ToString().Trim().Trim('.')
      if ($token.Length -gt 1) { $items.Add($token) }
      [void]$sb.Clear()
    } else {
      [void]$sb.Append($ch)
    }
  }
  $last = $sb.ToString().Trim().Trim('.')
  if ($last.Length -gt 1) { $items.Add($last) }
  return $items.ToArray()
}

function Extract-BpCode([string]$url) {
  if (-not $url) { return "" }
  $m = [regex]::Match($url, '(?i)(BP_\d+)')
  if ($m.Success) { return $m.Groups[1].Value.ToUpper() }
  return ""
}

function Norm-Key([string]$brand, [string]$name) {
  $b = ($brand -replace '[^a-zA-Z0-9]', '').ToLower()
  $n = ($name -replace '[^a-zA-Z0-9]', '').ToLower()
  # Strip repeated brand prefix from name
  if ($b.Length -gt 2 -and $n.StartsWith($b)) {
    $n = $n.Substring($b.Length)
  }
  return "$b|$n"
}

# 1. Load existing catalog & build ingredient function lookup + dedup maps
Write-Host "Loading existing catalog: $CatalogPath"
$existing = Get-Content -Raw -Encoding UTF8 $CatalogPath | ConvertFrom-Json

$ingFuncLookup = @{}
$existingProducts = New-Object System.Collections.Generic.List[object]
$bpToIdx = @{}
$keyToIdx = @{}
$maxIdNum = 0

foreach ($p in $existing.products) {
  # Preserve only original WAT-0001..WAT-0032 baseline if re-running script!
  if ($p.product_id -match '^WAT-(\d+)$') {
    $num = [int]$matches[1]
    if ($num -gt 32 -and $p.source_type -eq 'Watsons Malaysia Excel Dataset') {
      continue
    }
    if ($num -gt $maxIdNum) { $maxIdNum = $num }
  }

  # Ensure image_url property exists
  if (-not ($p.PSObject.Properties.Name -contains 'image_url')) {
    $p | Add-Member -NotePropertyName 'image_url' -NotePropertyValue $null
  }

  foreach ($ing in $p.ingredients) {
    $sk = if ($ing.search_key) { $ing.search_key.ToLower().Trim() } else { $ing.name.ToLower().Trim() }
    if ($sk -and -not $ingFuncLookup.ContainsKey($sk)) {
      $ingFuncLookup[$sk] = @{
        preliminary = $ing.preliminary_functions
        verified = $ing.verified_functions
        groups = $ing.normalized_function_groups
        status = $ing.verification_status
        checked = [bool]$ing.function_source_checked
        source = $ing.verification_source
        url = $ing.verification_url
      }
    }
  }

  $idx = $existingProducts.Count
  $existingProducts.Add($p)
  $bp = Extract-BpCode $p.source_url
  if ($bp) { $bpToIdx[$bp] = $idx }
  $nk = Norm-Key $p.brand $p.product_name
  if ($nk) { $keyToIdx[$nk] = $idx }
}

Write-Host "Baseline preserved products: $($existingProducts.Count) (known INCI lookup entries: $($ingFuncLookup.Count))"

# 2. Read .xlsx sheet1.xml (supports both inlineStr and sharedStrings.xml if present)
$zip = [System.IO.Compression.ZipFile]::OpenRead($XlsxPath)

$sharedStrings = @()
$ssEntry = $zip.GetEntry("xl/sharedStrings.xml")
if ($ssEntry) {
  $srSS = New-Object System.IO.StreamReader($ssEntry.Open())
  [xml]$ssXml = $srSS.ReadToEnd()
  $srSS.Close()
  $ssNs = New-Object System.Xml.XmlNamespaceManager($ssXml.NameTable)
  $ssNs.AddNamespace("x", "http://schemas.openxmlformats.org/spreadsheetml/2006/main")
  foreach ($si in $ssXml.SelectNodes("//x:si", $ssNs)) {
    $sharedStrings += $si.InnerText
  }
}

$sheetEntry = $zip.GetEntry("xl/worksheets/sheet1.xml")
$sr = New-Object System.IO.StreamReader($sheetEntry.Open())
[xml]$xml = $sr.ReadToEnd()
$sr.Close()
$zip.Dispose()

$ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
$ns.AddNamespace("x", "http://schemas.openxmlformats.org/spreadsheetml/2006/main")

$addedCount = 0
$enrichedCount = 0
$skippedCount = 0
$skippedReasons = @{}

function Count-Skip([string]$reason) {
  $script:skippedCount++
  if (-not $script:skippedReasons.ContainsKey($reason)) { $script:skippedReasons[$reason] = 0 }
  $script:skippedReasons[$reason]++
}

foreach ($r in $xml.SelectNodes("//x:sheetData/x:row", $ns)) {
  $rNum = [int]$r.GetAttribute("r")
  if ($rNum -eq 1) { continue }

  $cells = @{}
  foreach ($c in $r.SelectNodes("x:c", $ns)) {
    $ci = Get-ColIndex $c.GetAttribute("r")
    $t = $c.GetAttribute("t")
    $val = ""
    if ($t -eq "inlineStr") {
      $node = $c.SelectSingleNode("x:is/x:t", $ns)
      if ($node) { $val = $node.InnerText }
    } elseif ($t -eq "s") {
      $v = $c.SelectSingleNode("x:v", $ns)
      if ($v) { $val = $sharedStrings[[int]$v.InnerText] }
    } else {
      $v = $c.SelectSingleNode("x:v", $ns)
      if ($v) { $val = $v.InnerText }
    }
    $cells[$ci] = $val
  }

  $rawName = if ($cells.ContainsKey(1) -and $cells[1]) { $cells[1].Trim() } else { "" }
  $rawBrand = if ($cells.ContainsKey(2) -and $cells[2]) { $cells[2].Trim() } else { "" }
  $rawCat = if ($cells.ContainsKey(3) -and $cells[3]) { $cells[3].Trim() } else { "" }
  $rawPrice = if ($cells.ContainsKey(4) -and $cells[4]) { $cells[4].Trim() } else { "" }
  $rawSkinType = if ($cells.ContainsKey(5) -and $cells[5]) { $cells[5].Trim() } else { "" }
  $rawConcerns = if ($cells.ContainsKey(6) -and $cells[6]) { $cells[6].Trim() } else { "" }
  $rawSensitive = if ($cells.ContainsKey(7) -and $cells[7]) { $cells[7].Trim() } else { "" }
  $rawDesc = if ($cells.ContainsKey(8) -and $cells[8]) { $cells[8].Trim() } else { "" }
  $rawKeyIng = if ($cells.ContainsKey(9) -and $cells[9]) { $cells[9].Trim() } else { "" }
  $rawFullIng = if ($cells.ContainsKey(10) -and $cells[10]) { $cells[10].Trim() } else { "" }
  $rawUsage = if ($cells.ContainsKey(11) -and $cells[11]) { $cells[11].Trim() } else { "" }
  $rawImg = if ($cells.ContainsKey(13) -and $cells[13]) { $cells[13].Trim() } else { "" }
  $rawUrl = if ($cells.ContainsKey(14) -and $cells[14]) { $cells[14].Trim() } else { "" }
  $rawStatus = if ($cells.ContainsKey(15) -and $cells[15]) { $cells[15].Trim() } else { "" }

  if (-not $rawName) { continue }

  # Infer brand if missing on valid product rows (rows 13, 16, 74) vs skip brand divider rows
  if (-not $rawBrand) {
    if (-not $rawCat -and -not $rawFullIng) {
      Count-Skip "Section header / empty row"
      continue
    }
    if ($rawName -match '^CERAVE\b') { $rawBrand = 'CeraVe' }
    elseif ($rawName -match '^LA ROCHE[\s-]*POSAY\b') { $rawBrand = 'La Roche-Posay' }
    elseif ($rawName -match '^THE RAW\b') { $rawBrand = 'The Raw.' }
    else {
      Count-Skip "Missing brand"
      continue
    }
  }

  # Skip known corrupted/mismatched Watsons scrape rows
  if ($rawStatus -match 'page content mismatch') {
    Count-Skip "Watsons page mismatch (Needs Review)"
    continue
  }

  # Validate ingredients (use fullIngredients if valid, else fallback to keyIngredients if >= 2 items)
  $inciSource = $rawFullIng
  if (Is-SkuGarbage $inciSource) {
    if ($rawKeyIng -and $rawKeyIng.Length -ge 8) {
      $inciSource = $rawKeyIng
    } else {
      Count-Skip "Invalid/missing INCI (Needs Review)"
      continue
    }
  }

  $inciNames = @(Split-InciList $inciSource)
  if ($inciNames.Count -lt 2) {
    Count-Skip "Too few ingredients"
    continue
  }

  $brand = Normalize-Brand $rawBrand
  # Strip duplicate brand prefix at start of product name for cleaner UI cards
  $cleanName = $rawName
  if ($cleanName -match "(?i)^$([regex]::Escape($rawBrand))\s+(.+)$") {
    $cleanName = $matches[1].Trim()
  } elseif ($brand -eq 'LA ROCHE-POSAY' -and $cleanName -match '(?i)^la roche[\s-]*posay\s+(.+)$') {
    $cleanName = $matches[1].Trim()
  }

  $imgUrl = if ($rawImg -match '^https?://') { $rawImg } else { $null }

  # Check deduplication against existing records
  $bp = Extract-BpCode $rawUrl
  $nk = Norm-Key $brand $cleanName
  $matchIdx = -1
  if ($bp -and $bpToIdx.ContainsKey($bp)) { $matchIdx = $bpToIdx[$bp] }
  elseif ($keyToIdx.ContainsKey($nk)) { $matchIdx = $keyToIdx[$nk] }

  if ($matchIdx -ge 0) {
    # Enrich existing verified record with real Watsons image_url if it didn't have one
    if ($imgUrl -and -not $existingProducts[$matchIdx].image_url) {
      $existingProducts[$matchIdx].image_url = $imgUrl
      $enrichedCount++
    } else {
      Count-Skip "Duplicate already in catalog"
    }
    continue
  }

  $prices = Parse-Prices $rawPrice
  $cat = Normalize-Category $rawCat
  $size = Extract-Size $cleanName
  $isFace = Is-FacialProduct $cleanName $cat

  # Sanitize usage if Watsons leaked a SKU code into it
  $usage = if (Is-SkuGarbage $rawUsage) { "" } else { $rawUsage }

  # Include sensitive-safe flag into skin_type_as_listed if helpful
  $skinTypeText = if ($rawSkinType) { $rawSkinType } else { "All skin types" }
  if ($rawSensitive -match '(?i)^(yes|true)$' -and $skinTypeText -notmatch '(?i)sensitive') {
    $skinTypeText = "$skinTypeText, Sensitive"
  }

  # Build structured ingredient array
  $ingList = New-Object System.Collections.Generic.List[object]
  $ord = 1
  foreach ($iName in $inciNames) {
    $sk = $iName.ToLower().Trim()
    $known = if ($ingFuncLookup.ContainsKey($sk)) { $ingFuncLookup[$sk] } else { $null }
    $ingList.Add([ordered]@{
      order = $ord
      name = $iName
      search_key = $sk
      preliminary_functions = if ($known) { $known.preliminary } else { "" }
      verified_functions = if ($known) { $known.verified } else { $null }
      normalized_function_groups = if ($known) { $known.groups } else { $null }
      verification_status = if ($known) { $known.status } else { "Captured from Watsons MY dataset" }
      function_source_checked = if ($known) { $known.checked } else { $false }
      verification_source = if ($known) { $known.source } else { $null }
      verification_url = if ($known) { $known.url } else { $null }
    })
    $ord++
  }

  $maxIdNum++
  $prodId = "WAT-{0:D4}" -f $maxIdNum

  $newProd = [ordered]@{
    product_id = $prodId
    product_name = $cleanName
    brand = $brand
    category = $cat
    product_size = $size
    price_current_rm = $prices.current
    price_regular_rm = $prices.regular
    price_retrieved_date = (Get-Date -Format "yyyy-MM-dd")
    skin_type_as_listed = $skinTypeText
    skin_concerns_as_listed = if ($rawConcerns) { $rawConcerns } else { $null }
    product_description = $rawDesc
    how_to_use = $usage
    warnings = "External use only. Patch test before first use and stop use if irritation occurs."
    source_url = if ($rawUrl -match '^https?://') { $rawUrl } else { "" }
    image_url = $imgUrl
    source_type = "Watsons Malaysia Excel Dataset"
    data_status = if ($rawStatus) { $rawStatus } else { "Verified (Watsons MY)" }
    is_face_product = $isFace
    ingredients = $ingList.ToArray()
  }

  $idx = $existingProducts.Count
  $existingProducts.Add($newProd)
  if ($bp) { $bpToIdx[$bp] = $idx }
  if ($nk) { $keyToIdx[$nk] = $idx }
  $addedCount++
}

# 3. Recompute metadata and save
$facialCount = ($existingProducts | Where-Object { $_.is_face_product -eq $true }).Count
$nonFacialCount = $existingProducts.Count - $facialCount
$totalIngs = 0
$verifiedIngs = 0
$photoCount = 0
foreach ($p in $existingProducts) {
  if ($p.image_url) { $photoCount++ }
  foreach ($ing in $p.ingredients) {
    $totalIngs++
    if ($ing.function_source_checked -eq $true) { $verifiedIngs++ }
  }
}

$output = [ordered]@{
  catalog_name = "SkinAI Watsons Malaysia Facial Skincare Catalogue"
  catalog_version = "2.0"
  source_snapshot_date = (Get-Date -Format "yyyy-MM-dd")
  product_record_count = $existingProducts.Count
  facial_product_count = $facialCount
  non_facial_product_count = $nonFacialCount
  products_with_images_count = $photoCount
  ingredient_record_count = $totalIngs
  ingredient_function_verified_record_count = $verifiedIngs
  notes = @(
    "Expanded Watsons Malaysia skincare catalogue combining the original 32 COSMILE-verified records with the team's multi-brand Watsons Malaysia dataset.",
    "Non-facial products (body lotions, lip balms, hand creams) are excluded from facial recommendations by default.",
    "Products without captured current price are displayed as TBA and excluded from numeric budget filters.",
    "Re-run tools/import_watsons_xlsx.ps1 anytime after adding new brands (e.g., The Raw.) to the Excel sheet."
  )
  products = $existingProducts.ToArray()
}

$json = $output | ConvertTo-Json -Depth 10 -Compress
[System.IO.File]::WriteAllText((Resolve-Path $CatalogPath).Path, $json, (New-Object System.Text.UTF8Encoding $false))

Write-Host "`n=== IMPORT SUMMARY ==="
Write-Host "Added new products    : $addedCount"
Write-Host "Enriched with photos  : $enrichedCount"
Write-Host "Skipped rows          : $skippedCount"
foreach ($k in $skippedReasons.Keys) {
  Write-Host "  - $k : $($skippedReasons[$k])"
}
Write-Host "Total products in JSON: $($existingProducts.Count) (Facial: $facialCount, Non-facial: $nonFacialCount)"
Write-Host "Products with photos  : $photoCount"
Write-Host "Total INCI entries    : $totalIngs"
Write-Host "JSON file size        : $([math]::Round((Get-Item $CatalogPath).Length / 1MB, 2)) MB"
