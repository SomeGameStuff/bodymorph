param([string]$Texconv = $env:NEFARAM_TEXCONV)
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($Texconv)) { throw 'Set NEFARAM_TEXCONV to the DirectX texture converter.' }
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot
$out = Join-Path $root 'Textures\Actors\Character\slavetats\BodymorphAlterations'
$preview = Join-Path $PSScriptRoot 'previews'
New-Item -ItemType Directory -Path $preview -Force | Out-Null
# Original vector primitives: sparse islands, no face/hands coverage and transparent
# backgrounds. Keep the recipe so overlays can be regenerated without source art.
foreach ($name in @('troll_grayhide','troll_stone_scars','troll_attunement','rabbit_leap_sigils')) {
    $bitmap = [Drawing.Bitmap]::new(1024,1024,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bitmap)
    $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([Drawing.Color]::Transparent)
    if ($name -eq 'troll_grayhide') {
        $random = [Random]::new(734)
        foreach($center in @(@(490,780),@(565,780),@(465,900),@(590,900),@(140,780),@(175,890),@(390,300),@(650,300))) {
            for($i=0;$i -lt 14;$i++) {
                $x=$center[0]+$random.Next(-35,36); $y=$center[1]+$random.Next(-45,46)
                $brush=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb($random.Next(45,115),220,225,218))
                $g.FillEllipse($brush,$x,$y,$random.Next(14,38),$random.Next(10,26)); $brush.Dispose()
            }
        }
    } elseif($name -eq 'troll_stone_scars') {
        foreach($center in @(@(450,720),@(585,725),@(510,870),@(110,760),@(205,870),@(400,300),@(650,300))) {
            $pen=[Drawing.Pen]::new([Drawing.Color]::FromArgb(210,245,245,240),4.0)
            $points=[Drawing.PointF[]]@([Drawing.PointF]::new($center[0],$center[1]),[Drawing.PointF]::new($center[0]+14,$center[1]+24),[Drawing.PointF]::new($center[0]+5,$center[1]+42),[Drawing.PointF]::new($center[0]+24,$center[1]+70))
            $g.DrawLines($pen,$points)
            $g.DrawLine($pen,$center[0]+14,$center[1]+24,$center[0]+31,$center[1]+18)
            $g.DrawLine($pen,$center[0]+5,$center[1]+42,$center[0]-11,$center[1]+52)
            $pen.Dispose()
        }
    } else {
        $pen=[Drawing.Pen]::new([Drawing.Color]::FromArgb(230,255,255,255),5.0)
        $cx=512; $cy=835
        if($name -eq 'troll_attunement') {
            $rune=[Drawing.PointF[]]@([Drawing.PointF]::new($cx-22,$cy+40),[Drawing.PointF]::new($cx,$cy-45),[Drawing.PointF]::new($cx+22,$cy+40))
            $g.DrawLines($pen,$rune); $g.DrawLine($pen,$cx-18,$cy+15,$cx+18,$cy+15)
            $g.DrawLine($pen,$cx-30,$cy-6,$cx+30,$cy-6)
        } else {
            foreach($x in @(440,580)) {
                $g.DrawArc($pen,$x,760,45,80,30,300)
                $g.DrawEllipse($pen,$x+10,842,28,19)
                $g.DrawEllipse($pen,$x+7,830,8,12); $g.DrawEllipse($pen,$x+22,826,8,12)
            }
        }
        $pen.Dispose()
    }
    $g.Dispose()
    $png=Join-Path $preview "$name.png"
    $bitmap.Save($png,[Drawing.Imaging.ImageFormat]::Png); $bitmap.Dispose()
    & $Texconv -f BC7_UNORM -ft dds -m 0 -y -o $out $png | Out-Null
    if($LASTEXITCODE -ne 0) { throw "Texture conversion failed: $name" }
}
Write-Output 'Generated four original transparent body-overlay textures from vector primitives.'
