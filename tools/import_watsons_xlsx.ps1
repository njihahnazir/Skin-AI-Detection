<#
.SYNOPSIS
  Merges Skin Atelier's Watsons Malaysia Excel dataset (.xlsx) into
  assets/data/skinai_watsons_catalog_v1.json while preserving existing
  verified COSMILE records, applying verified INCI overrides, filtering
  out placeholder/SKU garbage, deduplicating cleanly, and compacting JSON
  output for fast web loading.

.USAGE
  powershell -ExecutionPolicy Bypass -File .\tools\import_watsons_xlsx.ps1
  powershell -ExecutionPolicy Bypass -File .\tools\import_watsons_xlsx.ps1 -XlsxPath "C:\path\to\updated.xlsx"
#>
param(
  [string]$XlsxPath = "$PSScriptRoot\Dataset_Product_Watsons_CLEAN_FINAL.xlsx",
  [string]$CatalogPath = "$PSScriptRoot\..\assets\data\skinai_watsons_catalog_v1.json",
  [string]$OverridesPath = "$PSScriptRoot\watsons_enrichment_overrides.json",
  [string]$ExtraCatalogPath = "$PSScriptRoot\axis_y_verified_catalog.json"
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
    '^beauty of joseon$'    { return 'BEAUTY OF JOSEON' }
    '^skin1004$'            { return 'SKIN1004' }
    '^cosrx$'               { return 'COSRX' }
    '^men''?s\s*biore$'     { return "MEN'S BIORE" }
    '^garnier\s*men$'       { return 'GARNIER MEN' }
    default                 { return $t.ToUpper() }
  }
}

function Parse-Prices([string]$raw) {
  if (-not $raw) { return @{ current = $null; regular = $null } }
  $s = $raw.Trim()
  if ($s -match 'semak|tba|n/a|pending|perlu') {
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
  $c = $cat.Trim()
  $c = $c -replace '(?i)\bmoisturizer\b', 'Moisturiser'
  if ($c -match '(?i)^(face\s*mask|sheet\s*mask)$') { return 'Mask' }
  if ($c -match '(?i)^eye\s*care$') { return 'Eye Cream' }
  if ($c -match '(?i)^exfoliant$') { return 'Exfoliator' }
  return $c
}

function Is-FacialProduct([string]$name, [string]$cat) {
  $v = ("$name $cat").ToLower()
  if ($v -match 'body care|body lotion|body wash|body cream|hand cream|foot cream|lip balm|lip care|lip oil|lip serum|deodorant|shampoo|conditioner|body scrub|body mist') {
    return $false
  }
  return $true
}

function Is-InvalidInci([string]$txt) {
  if (-not $txt) { return $true }
  $t = $txt.Trim()
  if ($t.Length -lt 8) { return $true }
  $low = $t.ToLower()
  # Filter out research notes, placeholders, and non-INCI summary sentences
  if ($low -match 'not found|not listed|not available|not disclosed|not published|verify on|verify against|semak|belum|n/a|tbd|perlu|key actives include|check packaging|not explicitly|unavailable|no full|not provided|ingredient list not|not shown|refer to packaging|accessible source') {
    return $true
  }
  # Watsons SKU code leak like "HADA OIL CTRL FOAM W. 160ML" or "SIM KTS FOAM FC WSH 150ML"
  if (($t -notmatch '[,;]') -and ($t -ceq $t.ToUpper()) -and ($t.Length -lt 65)) {
    return $true
  }
  return $false
}

function Is-SkuGarbage([string]$txt) {
  if (-not $txt) { return $true }
  $t = $txt.Trim()
  if ($t.Length -lt 12) { return $true }
  if (($t -notmatch '[,;]') -and ($t -ceq $t.ToUpper()) -and ($t.Length -lt 65)) {
    return $true
  }
  return $false
}

function Split-InciList([string]$raw) {
  if (-not $raw) { return @() }
  $clean = $raw.Trim()
  $clean = $clean -replace '(?i)^(full\s*)?ingredients\s*:\s*', ''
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
  if ($b.Length -gt 2 -and $n.StartsWith($b)) {
    $n = $n.Substring($b.Length)
  }
  return "$b|$n"
}

function Build-CompactIngredients([string[]]$inciNames, [hashtable]$ingFuncLookup, [ref]$verifiedCountRef) {
  $ingList = New-Object System.Collections.Generic.List[object]
  foreach ($iName in $inciNames) {
    $cleanName = $iName.Trim()
    if (-not $cleanName) { continue }
    $sk = $cleanName.ToLower()
    $known = if ($ingFuncLookup.ContainsKey($sk)) { $ingFuncLookup[$sk] } else { $null }
    if ($known -and ($known.checked -or $known.verified -or $known.preliminary)) {
      $obj = [ordered]@{ name = $cleanName }
      if ($known.verified) { $obj.verified_functions = $known.verified }
      elseif ($known.preliminary) { $obj.preliminary_functions = $known.preliminary }
      if ($known.groups) { $obj.normalized_function_groups = $known.groups }
      if ($known.checked) {
        $obj.function_source_checked = $true
        $verifiedCountRef.Value++
      }
      if ($known.status) { $obj.verification_status = $known.status }
      if ($known.url) { $obj.verification_url = $known.url }
      $ingList.Add($obj)
    } else {
      # Compact string format natively parsed by ProductDataService._parseProduct()
      $ingList.Add($cleanName)
    }
  }
  return ,$ingList.ToArray()
}

# 0. Load verified enrichment overrides (if present)
$overrideMap = @{}
if ($OverridesPath -and (Test-Path $OverridesPath)) {
  $ovJson = Get-Content -Raw -Encoding UTF8 $OverridesPath | ConvertFrom-Json
  foreach ($ov in $ovJson.overrides) {
    $ok = Norm-Key (Normalize-Brand $ov.brand) $ov.name
    $overrideMap[$ok] = $ov
  }
  Write-Host "Loaded verified overrides: $($overrideMap.Count)"
}

# 1. Load existing catalog & preserve original WAT-0001..WAT-0032 COSMILE baseline + INCI lookup
Write-Host "Loading existing catalog: $CatalogPath"
$existing = Get-Content -Raw -Encoding UTF8 $CatalogPath | ConvertFrom-Json

$ingFuncLookup = @{}
$existingProducts = New-Object System.Collections.Generic.List[object]
$bpToIdx = @{}
$keyToIdx = @{}
$maxIdNum = 0

foreach ($p in $existing.products) {
  # Collect verified COSMILE ingredient functions from ALL existing records first
  foreach ($ing in $p.ingredients) {
    if ($ing -is [string]) { continue }
    $sk = if ($ing.PSObject.Properties.Name -contains 'search_key' -and $ing.search_key) {
      $ing.search_key.ToLower().Trim()
    } else {
      $ing.name.ToLower().Trim()
    }
    $checked = ($ing.PSObject.Properties.Name -contains 'function_source_checked') -and [bool]$ing.function_source_checked
    $verFn = if ($ing.PSObject.Properties.Name -contains 'verified_functions') { $ing.verified_functions } else { $null }
    $preFn = if ($ing.PSObject.Properties.Name -contains 'preliminary_functions') { $ing.preliminary_functions } else { "" }
    if ($sk -and ($checked -or $verFn -or $preFn) -and -not $ingFuncLookup.ContainsKey($sk)) {
      $ingFuncLookup[$sk] = @{
        preliminary = $preFn
        verified = $verFn
        groups = if ($ing.PSObject.Properties.Name -contains 'normalized_function_groups') { $ing.normalized_function_groups } else { $null }
        status = if ($ing.PSObject.Properties.Name -contains 'verification_status') { $ing.verification_status } else { $null }
        checked = $checked
        url = if ($ing.PSObject.Properties.Name -contains 'verification_url') { $ing.verification_url } else { $null }
      }
    }
  }

  # Preserve original WAT-0001..WAT-0032 COSMILE baseline (including the 19 small-brand products)
  if ($p.product_id -match '^WAT-(\d+)$') {
    $num = [int]$matches[1]
    if ($num -gt 32 -and $p.source_type -eq 'Watsons Malaysia Excel Dataset') {
      continue
    }
    if ($num -gt $maxIdNum) { $maxIdNum = $num }
  }

  # Re-compact preserved baseline product ingredients cleanly too
  $baseInciNames = @()
  foreach ($ing in $p.ingredients) {
    if ($ing -is [string]) { $baseInciNames += $ing }
    elseif ($ing.name) { $baseInciNames += $ing.name }
  }
  $dummyVer = 0
  $compactBaseIngs = Build-CompactIngredients $baseInciNames $ingFuncLookup ([ref]$dummyVer)

  $preserved = [ordered]@{
    product_id = $p.product_id
    product_name = $p.product_name
    brand = Normalize-Brand $p.brand
    category = Normalize-Category $p.category
    product_size = if ($p.product_size) { $p.product_size } else { Extract-Size $p.product_name }
    price_current_rm = $p.price_current_rm
    price_regular_rm = $p.price_regular_rm
    price_retrieved_date = $p.price_retrieved_date
    skin_type_as_listed = $p.skin_type_as_listed
    skin_concerns_as_listed = $p.skin_concerns_as_listed
    product_description = $p.product_description
    how_to_use = $p.how_to_use
    warnings = $p.warnings
    source_url = $p.source_url
    image_url = if ($p.PSObject.Properties.Name -contains 'image_url') { $p.image_url } else { $null }
    source_type = $p.source_type
    data_status = $p.data_status
    is_face_product = [bool]$p.is_face_product
    ingredients = @($compactBaseIngs)
  }

  $idx = $existingProducts.Count
  $existingProducts.Add($preserved)
  $bp = Extract-BpCode $preserved.source_url
  if ($bp) { $bpToIdx[$bp] = $idx }
  $nk = Norm-Key $preserved.brand $preserved.product_name
  if ($nk) { $keyToIdx[$nk] = $idx }
}

Write-Host "Baseline preserved products: $($existingProducts.Count) (known COSMILE INCI entries: $($ingFuncLookup.Count))"

# 2. Read .xlsx sheet1.xml (supports both inlineStr and sharedStrings.xml)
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
$overrideAppliedCount = 0
$keyActivesFallbackCount = 0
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

  # Skip brand section divider rows and empty stub rows (rows 13, 16, 74)
  if (-not $rawBrand) {
    if (-not $rawCat -and -not $rawFullIng -and -not $rawDesc) {
      Count-Skip "Section header / empty stub row"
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

  # Skip known corrupted/mismatched Watsons scrape rows flagged in status
  if ($rawStatus -match 'page content mismatch') {
    Count-Skip "Watsons page mismatch (Needs Review)"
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

  # Apply verified overrides (official INCI for 24 zero-INCI products + Men's Biore description fix)
  $nk = Norm-Key $brand $cleanName
  $ov = if ($overrideMap.ContainsKey($nk)) { $overrideMap[$nk] } else { $null }
  $usedOverride = $false
  if ($ov) {
    if ($ov.PSObject.Properties.Name -contains 'description' -and $ov.description) {
      $rawDesc = $ov.description
    }
    if ($ov.PSObject.Properties.Name -contains 'fullIngredients' -and $ov.fullIngredients) {
      $rawFullIng = $ov.fullIngredients
      $usedOverride = $true
      $overrideAppliedCount++
    }
  }

  # Also guard against accidental L'Oreal hair gel copy anywhere
  if ($rawDesc -match "(?i)L'Oreal StudioLine|Invisi Mineral FX Gel") {
    $rawDesc = "$brand $cleanName facial skincare product."
  }

  # Validate ingredients strictly: full INCI -> verified override -> real keyIngredients (never placeholder sentences!)
  $inciSource = $rawFullIng
  $usedKeyActivesOnly = $false
  if (Is-InvalidInci $inciSource) {
    if ($rawKeyIng -and -not (Is-InvalidInci $rawKeyIng)) {
      $inciSource = $rawKeyIng
      $usedKeyActivesOnly = $true
      $keyActivesFallbackCount++
    } else {
      Count-Skip "Invalid/missing INCI"
      continue
    }
  }

  $inciNames = @(Split-InciList $inciSource)
  if ($inciNames.Count -lt 1) {
    Count-Skip "Empty parsed ingredients"
    continue
  }

  $imgUrl = if ($rawImg -match '^https?://') { $rawImg } else { $null }

  # Check deduplication against existing records
  $bp = Extract-BpCode $rawUrl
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

  $dummyVer = 0
  $compactIngs = Build-CompactIngredients $inciNames $ingFuncLookup ([ref]$dummyVer)

  $finalStatus = if ($usedOverride) {
    "Verified Official INCI (Watsons MY / INCIDecoder)"
  } elseif ($usedKeyActivesOnly) {
    "Key Actives Verified (Partial INCI)"
  } elseif ($rawStatus) {
    $rawStatus
  } else {
    "Verified (Watsons MY)"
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
    data_status = $finalStatus
    is_face_product = $isFace
    ingredients = @($compactIngs)
  }

  $idx = $existingProducts.Count
  $existingProducts.Add($newProd)
  if ($bp) { $bpToIdx[$bp] = $idx }
  if ($nk) { $keyToIdx[$nk] = $idx }
  $addedCount++
}

# 2b. Merge verified supplementary brand catalog (e.g. AXIS-Y Malaysia lineup)
$extraAddedCount = 0
if ($ExtraCatalogPath -and (Test-Path $ExtraCatalogPath)) {
  $extraJson = Get-Content -Raw -Encoding UTF8 $ExtraCatalogPath | ConvertFrom-Json
  foreach ($ep in $extraJson.products) {
    $brand = Normalize-Brand $ep.brand
    $cleanName = $ep.name.Trim()
    $nk = Norm-Key $brand $cleanName
    if ($keyToIdx.ContainsKey($nk)) { continue }
    $inciNames = @(Split-InciList $ep.fullIngredients)
    if ($inciNames.Count -lt 2) { continue }
    $dummyVer = 0
    $compactIngs = Build-CompactIngredients $inciNames $ingFuncLookup ([ref]$dummyVer)
    $cat = Normalize-Category $ep.category
    $size = Extract-Size $cleanName
    $priceVal = [math]::Round([double]$ep.priceRM, 2)
    $maxIdNum++
    $prodId = "WAT-{0:D4}" -f $maxIdNum
    $newProd = [ordered]@{
      product_id = $prodId
      product_name = $cleanName
      brand = $brand
      category = $cat
      product_size = $size
      price_current_rm = $priceVal
      price_regular_rm = $priceVal
      price_retrieved_date = (Get-Date -Format "yyyy-MM-dd")
      skin_type_as_listed = if ($ep.listedSkinType) { $ep.listedSkinType } else { "All skin types" }
      skin_concerns_as_listed = if ($ep.listedConcerns) { $ep.listedConcerns } else { $null }
      product_description = if ($ep.description) { $ep.description } else { "" }
      how_to_use = if ($ep.usage) { $ep.usage } else { "" }
      warnings = "External use only. Patch test before first use and stop use if irritation occurs."
      source_url = if ($ep.sourceUrl) { $ep.sourceUrl } else { "" }
      image_url = $null
      source_type = "Watsons Malaysia Excel Dataset"
      data_status = "Verified Official INCI (AXIS-Y MY)"
      is_face_product = $true
      ingredients = @($compactIngs)
    }
    $idx = $existingProducts.Count
    $existingProducts.Add($newProd)
    $keyToIdx[$nk] = $idx
    $extraAddedCount++
  }
  Write-Host "Merged verified supplementary brand products (AXIS-Y): $extraAddedCount"
}

# 3. Recompute metadata and save
$facialCount = ($existingProducts | Where-Object { $_.is_face_product -eq $true }).Count
$nonFacialCount = $existingProducts.Count - $facialCount
$totalIngs = 0
$verifiedIngs = 0
$photoCount = 0
$brandSet = @{}
foreach ($p in $existingProducts) {
  if ($p.image_url) { $photoCount++ }
  if ($p.is_face_product) { $brandSet[$p.brand] = $true }
  foreach ($ing in $p.ingredients) {
    $totalIngs++
    if (($ing -isnot [string]) -and $ing.Contains('function_source_checked') -and $ing['function_source_checked'] -eq $true) {
      $verifiedIngs++
    }
  }
}

$output = [ordered]@{
  catalog_name = "Skin Atelier Watsons Malaysia Facial Skincare Catalogue"
  catalog_version = "3.0"
  source_snapshot_date = (Get-Date -Format "yyyy-MM-dd")
  product_record_count = $existingProducts.Count
  facial_product_count = $facialCount
  non_facial_product_count = $nonFacialCount
  facial_brand_count = $brandSet.Count
  products_with_images_count = $photoCount
  ingredient_record_count = $totalIngs
  ingredient_function_verified_record_count = $verifiedIngs
  notes = @(
    "Expanded Watsons Malaysia skincare catalogue combining the original COSMILE-verified baseline with the cleaned 28-brand Watsons Malaysia Excel dataset.",
    "Placeholder INCI strings and Watsons SKU leaks are strictly filtered; 24 previously blank products were enriched from verified official INCI sources.",
    "Non-facial products (body care, lip care, hand/foot creams) are excluded from facial recommendations by default.",
    "Re-run tools/import_watsons_xlsx.ps1 anytime after updating tools/Dataset_Product_Watsons_CLEAN_FINAL.xlsx."
  )
  products = $existingProducts.ToArray()
}

$json = $output | ConvertTo-Json -Depth 10 -Compress
[System.IO.File]::WriteAllText((Resolve-Path $CatalogPath).Path, $json, (New-Object System.Text.UTF8Encoding $false))

$sizeMB = [math]::Round((Get-Item $CatalogPath).Length / 1MB, 2)
Write-Host "`n=== IMPORT SUMMARY ==="
Write-Host "Total catalog records : $($existingProducts.Count) (Facial: $facialCount, Non-facial: $nonFacialCount)"
Write-Host "Facial brands         : $($brandSet.Count)"
Write-Host "With Watsons photos   : $photoCount"
Write-Host "Added new products    : $addedCount"
Write-Host "Enriched with photos  : $enrichedCount"
Write-Host "Verified INCI applied : $overrideAppliedCount"
Write-Host "Key-actives fallback  : $keyActivesFallbackCount"
Write-Host "Output JSON size      : $sizeMB MB"
Write-Host "Skipped rows          : $skippedCount"
foreach ($k in $skippedReasons.Keys) {
  Write-Host "  - $k : $($skippedReasons[$k])"
}
