# Zetamel overlays - mini servidor local
# Sirve los archivos de esta carpeta en http://localhost:8787/
# Así los overlays corren "desde tu PC" y pueden hablar con TikFinity (ws://localhost:21213).
# También guarda la PARED DEL CUARTO (seguidores) en la carpeta "pared": lista + fotos descargadas.
# Dejá esta ventana abierta mientras estás en vivo. Cerrala para apagarlo.

$port = 8787
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$wallDir = Join-Path $root "pared"
$avaDir = Join-Path $wallDir "fotos"
$wallFile = Join-Path $wallDir "pared.json"
New-Item -ItemType Directory -Force -Path $avaDir | Out-Null
if (-not (Test-Path $wallFile)) { [IO.File]::WriteAllText($wallFile, "[]", (New-Object Text.UTF8Encoding $false)) }
$datosDir = Join-Path $root "datos"; New-Item -ItemType Directory -Force -Path $datosDir | Out-Null
$respFile = Join-Path $datosDir "respaldo.json"
$sonDir = Join-Path $root "sonidos"; New-Item -ItemType Directory -Force -Path $sonDir | Out-Null
# --- sonidos de ambiente reales (BigSoundBank, licencia CC0 / dominio público) ---
$ambDir = Join-Path $sonDir "ambiente"; New-Item -ItemType Directory -Force -Path $ambDir | Out-Null
$ambSrc = [ordered]@{ "lluvia"="1019"; "tormenta"="0740"; "trueno1"="3113"; "trueno2"="3114"; "trueno3"="2718"; "viento"="0154"; "brisa"="0147"; "pajaros"="3575"; "atardecer"="1859"; "grillos"="1880"; "ladrido"="0916" }
foreach ($k in $ambSrc.Keys) {
  $f = Join-Path $ambDir ($k + ".mp3")
  if (-not (Test-Path $f)) {
    try { Invoke-WebRequest -Uri ("https://bigsoundbank.com/UPLOAD/mp3/" + $ambSrc[$k] + ".mp3") -OutFile $f -UseBasicParsing -TimeoutSec 60; Write-Host ("  ambiente: bajé " + $k) -ForegroundColor DarkGray }
    catch { Write-Host ("  ambiente: no pude bajar " + $k + " (podés poner tu propio " + $k + ".mp3 en sonidos\ambiente)") -ForegroundColor DarkYellow }
  }
}
$script:cmdQ = New-Object System.Collections.ArrayList
$script:estado = "{}"
$casaFile = Join-Path $datosDir "casa-estado.json"
$script:casa = "{}"; if (Test-Path $casaFile) { try { $script:casa = [IO.File]::ReadAllText($casaFile, (New-Object Text.UTF8Encoding $false)) } catch {} }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")
try { $listener.Start() } catch { Write-Host "No pude abrir el puerto $port. ¿Ya hay otra ventana del servidor abierta?"; Read-Host "Enter para cerrar"; exit }

Write-Host ""
Write-Host "  ZETAMEL OVERLAYS - servidor local encendido" -ForegroundColor Magenta
Write-Host "  BOTONERA KICK+TIKTOK: http://localhost:$port/botonera-casa.html" -ForegroundColor Green
Write-Host "  TOP LAIKIS:    http://localhost:$port/zetamel-toptaps.html" -ForegroundColor Cyan
Write-Host "  PATROCINIOS:   http://localhost:$port/zetamel-patrocinios.html" -ForegroundColor Cyan
Write-Host "  SEGUIDORES:    http://localhost:$port/zetamel-seguidores.html" -ForegroundColor Cyan
Write-Host "  CUARTO/PARED:  http://localhost:$port/zetamel-cuarto.html" -ForegroundColor Cyan
Write-Host "  CASA COPITO:   http://localhost:$port/copito-final.html?layout=pantalla&modo=dark" -ForegroundColor Yellow
Write-Host "  AMBIENTE (sonido aparte): http://localhost:$port/copito-ambiente.html" -ForegroundColor Green
Write-Host "  CLIMA SOBRE LA CAM (arriba de tu cam): http://localhost:$port/copito-clima-cam.html" -ForegroundColor Green
Write-Host "  BOTONERA EN VIVO: http://localhost:$port/copito-panel.html  (abrila en tu Chrome, no en LIVE Studio)" -ForegroundColor Green
Write-Host "  Sonidos propios: dejá mp3/wav en la carpeta sonidos (ej: rosa.mp3, visita.mp3)" -ForegroundColor DarkGray
Write-Host "  Respaldo de puntos: carpeta datos\respaldo.json (se guarda solo cada minuto)" -ForegroundColor DarkGray
Write-Host "  Dejá esta ventana abierta mientras estés en vivo."
Write-Host ""

$utf8 = New-Object Text.UTF8Encoding $false
$types = @{ ".html"="text/html; charset=utf-8"; ".css"="text/css"; ".js"="application/javascript"; ".png"="image/png"; ".jpg"="image/jpeg"; ".jpeg"="image/jpeg"; ".webp"="image/webp"; ".svg"="image/svg+xml"; ".json"="application/json; charset=utf-8"; ".woff2"="font/woff2"; ".woff"="font/woff"; ".mp3"="audio/mpeg"; ".wav"="audio/wav"; ".ogg"="audio/ogg"; ".m4a"="audio/mp4" }

function Send-Json($res, $text) {
  $bytes = $utf8.GetBytes($text)
  $res.ContentType = "application/json; charset=utf-8"
  $res.Headers.Add("Cache-Control", "no-store")
  $res.OutputStream.Write($bytes, 0, $bytes.Length)
}

function Read-Wall {
  $raw = [IO.File]::ReadAllText($wallFile, $utf8)
  $out = @()
  if (-not [string]::IsNullOrWhiteSpace($raw)) {
    $parsed = ConvertFrom-Json $raw
    foreach ($i in $parsed) { $out += $i }
  }
  return ,$out
}

function Save-Wall($list) {
  $json = ConvertTo-Json -InputObject @($list) -Depth 4 -Compress
  if ($null -eq $json -or $json -eq "") { $json = "[]" }
  [IO.File]::WriteAllText($wallFile, $json, $utf8)
}

while ($listener.IsListening) {
  $ctx = $listener.GetContext()
  $req = $ctx.Request; $res = $ctx.Response
  try {
    $path0 = $req.Url.AbsolutePath

    if ($path0 -eq "/foto") {
      # trae la foto de perfil de TikTok para que el 3D la pueda usar (solo CDNs de TikTok)
      $u = [string]$req.QueryString["url"]
      $okHost = $false
      try { $h = ([Uri]$u).Host; $okHost = ($u -match '^https://') -and ($h -match '(tiktokcdn|tiktokcdn-us|ibyteimg|muscdn|byteimg)\.com$') } catch {}
      if ($okHost) {
        $cacheDir = Join-Path $wallDir "cache"; New-Item -ItemType Directory -Force -Path $cacheDir | Out-Null
        $md5 = [BitConverter]::ToString((New-Object Security.Cryptography.MD5CryptoServiceProvider).ComputeHash($utf8.GetBytes($u))) -replace '-',''
        $cf = Join-Path $cacheDir ($md5 + ".img")
        if (-not (Test-Path $cf)) { (New-Object Net.WebClient).DownloadFile($u, $cf) }
        $bytes = [IO.File]::ReadAllBytes($cf)
        $res.ContentType = "image/jpeg"; $res.Headers.Add("Access-Control-Allow-Origin", "*"); $res.Headers.Add("Cache-Control", "max-age=86400")
        $res.OutputStream.Write($bytes, 0, $bytes.Length)
      } else { $res.StatusCode = 400 }
    }
    elseif ($path0 -eq "/cmd/send" -and $req.HttpMethod -eq "POST") {
      $body = (New-Object IO.StreamReader($req.InputStream, $utf8)).ReadToEnd()
      try { $o = ConvertFrom-Json $body; [void]$script:cmdQ.Add($o) } catch {}
      Send-Json $res "{""ok"":true}"
    }
    elseif ($path0 -eq "/cmd/poll") {
      $json = ConvertTo-Json -InputObject @($script:cmdQ.ToArray()) -Depth 4 -Compress
      if ($script:cmdQ.Count -eq 0) { $json = "[]" }
      $script:cmdQ.Clear()
      Send-Json $res $json
    }
    elseif ($path0 -eq "/cmd/estado") {
      if ($req.HttpMethod -eq "POST") { $script:estado = (New-Object IO.StreamReader($req.InputStream, $utf8)).ReadToEnd(); Send-Json $res "{""ok"":true}" }
      else { Send-Json $res $script:estado }
    }
    elseif ($path0 -eq "/casa/estado") {
      # estado compartido Kick + TikTok (clima, boliche): lo escribe la botonera unificada
      if ($req.HttpMethod -eq "POST") { $b2 = (New-Object IO.StreamReader($req.InputStream, $utf8)).ReadToEnd(); if ($b2.Length -lt 20000) { $script:casa = $b2; try { [IO.File]::WriteAllText($casaFile, $b2, $utf8) } catch {} }; Send-Json $res "{""ok"":true}" }
      else { Send-Json $res $script:casa }
    }
    elseif ($path0 -eq "/datos/leer") {
      if (Test-Path $respFile) { Send-Json $res ([IO.File]::ReadAllText($respFile, $utf8)) } else { Send-Json $res "{}" }
    }
    elseif ($path0 -eq "/datos/guardar" -and $req.HttpMethod -eq "POST") {
      $body = (New-Object IO.StreamReader($req.InputStream, $utf8)).ReadToEnd()
      if ($body.Length -gt 2 -and $body.Length -lt 5000000) {
        try { $null = ConvertFrom-Json $body; [IO.File]::WriteAllText($respFile, $body, $utf8); [IO.File]::WriteAllText((Join-Path $datosDir ("respaldo-" + (Get-Date).ToString("yyyy-MM-dd") + ".json")), $body, $utf8) } catch {}
      }
      Send-Json $res "{""ok"":true}"
    }
    elseif ($path0 -eq "/sonidos/lista") {
      $names = @(Get-ChildItem -Path $sonDir -File | Where-Object { $_.Extension -match '^\.(mp3|wav|ogg|m4a)$' } | ForEach-Object { $_.Name })
      Send-Json $res (ConvertTo-Json -InputObject $names -Compress)
    }
    elseif ($path0 -eq "/pared/lista") {
      Send-Json $res ([IO.File]::ReadAllText($wallFile, $utf8))
    }
    elseif ($path0 -eq "/pared/agregar" -and $req.HttpMethod -eq "POST") {
      $body = (New-Object IO.StreamReader($req.InputStream, $utf8)).ReadToEnd()
      $p = ConvertFrom-Json $body
      $id = ([string]$p.id) -replace '[^A-Za-z0-9._-]', '_'
      if ($id.Length -gt 60) { $id = $id.Substring(0, 60) }
      $list = Read-Wall
      $existing = $list | Where-Object { $_.id -eq $id } | Select-Object -First 1
      if ($existing) {
        Send-Json $res (ConvertTo-Json -InputObject $existing -Compress)
      } else {
        $foto = ""
        $url = [string]$p.pic
        if ($url -match '^https://') {
          try {
            $out = Join-Path $avaDir ($id + ".jpg")
            Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing -TimeoutSec 8
            $foto = "pared/fotos/" + $id + ".jpg"
          } catch { $foto = "" }
        }
        $entry = [pscustomobject]@{ id = $id; name = [string]$p.name; handle = [string]$p.handle; foto = $foto; fecha = (Get-Date).ToString("yyyy-MM-dd") }
        $list = @($list) + @($entry)
        Save-Wall $list
        Write-Host ("  + pared: @" + $entry.handle) -ForegroundColor Magenta
        Send-Json $res (ConvertTo-Json -InputObject $entry -Compress)
      }
    }
    else {
      $rel = [Uri]::UnescapeDataString($path0.TrimStart('/'))
      if ([string]::IsNullOrEmpty($rel)) { $rel = "zetamel-toptaps.html" }
      $path = [IO.Path]::GetFullPath((Join-Path $root $rel))
      if ($path.StartsWith($root) -and (Test-Path $path -PathType Leaf)) {
        $bytes = [IO.File]::ReadAllBytes($path)
        $ext = [IO.Path]::GetExtension($path).ToLower()
        $res.ContentType = $(if ($types.ContainsKey($ext)) { $types[$ext] } else { "application/octet-stream" })
        $res.Headers.Add("Cache-Control", "no-store")
        $res.OutputStream.Write($bytes, 0, $bytes.Length)
      } else { $res.StatusCode = 404 }
    }
  } catch { try { $res.StatusCode = 500 } catch {} }
  try { $res.Close() } catch {}
}
