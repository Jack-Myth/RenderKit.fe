# Regenerate painted plates, notices and electronics on Windows.
Add-Type -AssemblyName System.Drawing
$bitmap = [Drawing.Bitmap]::new(2048,1280)
$g = [Drawing.Graphics]::FromImage($bitmap)
$g.TextRenderingHint = 'AntiAliasGridFit'
$g.SmoothingMode = 'AntiAlias'
$fmt = [Drawing.StringFormat]::new()
$fmt.Alignment = 'Center'
$fmt.LineAlignment = 'Center'
function New-Ink($c) { [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#'+$c)) }
function Set-Tile($i,$bg) {
    $g.ResetTransform()
    $g.TranslateTransform(($i%4)*512,[Math]::Floor($i/4)*160)
    $g.FillRectangle((New-Ink $bg),0,0,512,160)
}
function Add-Letter($s,$x,$y,$size,$color='FFFCE9') {
    $f = [Drawing.Font]::new('Microsoft YaHei',$size,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    $g.DrawString($s,$f,(New-Ink $color),[Drawing.PointF]::new($x,$y),$fmt)
    $f.Dispose()
}
function Add-Plate($i,$s,$fg,$bg,$size=76) {
    Set-Tile $i $bg
    $pen = [Drawing.Pen]::new((New-Ink $fg),4)
    $g.DrawRectangle($pen,9,9,493,141)
    Add-Letter $s 256 76 $size $fg
}
$blue='1F5066'
$cream='FFF4D5'
Add-Plate 0 '晴 浦 漁 協' $cream $blue
Add-Plate 1 '待 合 室' $blue $cream
Set-Tile 2 '235249'
Add-Letter '本日の朝市     6 / 17' 256 24 31
Add-Letter 'マグロ   1,800 円   サバ    320 円' 256 68 26
Add-Letter 'アジ        450 円   イカ    620 円' 256 111 26 'FFDA8C'
Set-Tile 3 'FFF2CC'
Add-Letter '晴浦港   定期船  時刻表' 256 26 32 $blue
Add-Letter '  青島     07:20    10:30    14:00' 256 73 28 $blue
Add-Letter '  本町     08:15    12:10    17:40' 256 118 28 'C34226'
Set-Tile 4 '073C42'
$pen = [Drawing.Pen]::new((New-Ink '4DD48D'),3)
foreach ($i in 1..4) { $g.DrawEllipse($pen,(240-38*$i),(80-18*$i),(76*$i),(36*$i)) }
$g.DrawLine($pen,240,80,335,24)
$g.FillEllipse((New-Ink 'FAFF85'),315,52,18,11)
Add-Letter 'N' 37 26 23
Add-Letter '12.5' 435 129 31 '94FEC1'
Set-Tile 5 '073760'
foreach ($i in 0..80) {
    $y = 95+22*[Math]::Sin($i*0.17)
    $g.FillRectangle((New-Ink '39F8EA'),$i*6,$y,6,14)
    $g.FillRectangle((New-Ink 'FF9F44'),$i*6,($y+14),6,26)
}
Add-Letter '魚群   6.3 m' 147 30 34
foreach ($i in 6,7,8) {
    Set-Tile $i '99DAE7'
    if ($i -eq 6) {
        $g.FillEllipse((New-Ink 'E6D599'),-0,0,178,157)
        $g.FillEllipse((New-Ink 'CCE391'),316,48,180,84)
        $g.DrawLines([Drawing.Pen]::new((New-Ink 'C63728'),6),[Drawing.Point[]]@('65,70','268,107','303,54','438,29'))
        Add-Letter 'N ↑' 443 132 27 $blue
    } elseif ($i -eq 7) {
        Add-Plate 7 '満潮   5:40   18:20' $blue $cream 44
    } else {
        $g.FillRectangle((New-Ink '24718A'),0,78,512,82)
        $g.FillEllipse((New-Ink 'FFA672'),65,29,315,91)
        $g.FillPolygon((New-Ink 'FFD399'),[Drawing.Point[]]@('349,74','437,17','434,132'))
        $g.FillEllipse((New-Ink $blue),111,47,20,18)
        Add-Letter '08.22' 433 126 24
    }
}
Set-Tile 10 '542F27'
$g.FillRectangle((New-Ink 'FFDA81'),19,19,474,61)
Add-Letter '87   90   92   96   102   108' 256 49 28 $blue
foreach ($i in 0..21) { $g.FillRectangle((New-Ink 'D39063'),(24+16*$i),97,7,47) }
foreach ($i in 384,448) { $g.FillEllipse((New-Ink 'EAD7AC'),$i,94,50,51) }
Add-Plate 11 'ヒカリ 飲料' $cream 'D6382F'
Add-Plate 12 '晴 浦 灯 台' $blue $cream
Add-Plate 13 '安 全' $cream 'BA3A2C'
Add-Plate 14 '朝 凪 丸' $blue 'F6F9ED'
Add-Plate 15 '潮 風 丸' $blue 'F6F9ED'
Add-Plate 16 '日 向 丸' 'BA3A2C' 'F6F9ED'
Add-Plate 18 '製 氷' $cream $blue
Set-Tile 19 '297589'
Add-Letter '晴 浦 港' 256 46 66
$g.FillRectangle((New-Ink 'FCE4AD'),0,96,512,64)
Add-Letter '▲   注 意 落 水' 256 125 42 'B9452E'
Add-Plate 20 '♪  BRASS BAND' $cream 'D04727' 51
Add-Plate 21 '晴浦高校  ♫' $cream $blue 58
foreach ($i in 22..26) { Add-Plate $i ('0'+($i-21)) $blue $cream 114 }
$bitmap.Save((Join-Path $PSScriptRoot '../../examples/Sunshower/assets/textures/Plates.png'),[Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$bitmap.Dispose()
