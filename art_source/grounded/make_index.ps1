# Compose a compact visual index from genuine, unretouched Godot frames.
# The JSON list comes from the tour logs. Never manufacture missing views.
[CmdletBinding()]
param (
    [Parameter(Mandatory=$true)][string]$Index,
    [Parameter(Mandatory=$true)][string]$Frames,
    [Parameter(Mandatory=$true)][string]$Destination
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$paper = [System.Drawing.Brushes]::Ivory
$warm = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(225,191,127))
$thin = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(175,190,191))
$label = [System.Drawing.Font]::new('Segoe UI',13,[System.Drawing.FontStyle]::Bold,[System.Drawing.GraphicsUnit]::Pixel)
$small = [System.Drawing.Font]::new('Segoe UI',13,[System.Drawing.FontStyle]::Regular,[System.Drawing.GraphicsUnit]::Pixel)
$heading = [System.Drawing.Font]::new('Georgia',22,[System.Drawing.FontStyle]::Regular,[System.Drawing.GraphicsUnit]::Pixel)
$target=[System.IO.Directory]::CreateDirectory($Destination)
$indexData=Get-Content -LiteralPath $Index -Raw -Encoding UTF8 | ConvertFrom-Json
try {
    foreach ($page in $indexData.pages) {
        if (-not ($page.name -match '^[a-z]+-[a-z0-9-]+$')) { throw "Sheet name $($page.name)" }
        $canvas = [System.Drawing.Bitmap]::new(1000, (90+$page.rows.Count*308))
        $draw=[System.Drawing.Graphics]::FromImage($canvas)
        try {
            $draw.Clear([System.Drawing.Color]::FromArgb(27,31,34))
            $draw.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $draw.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
            $draw.TextRenderingHint=[System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
            $draw.DrawString([string]$page.title,$heading,$paper,14,13)
            $draw.DrawString('ASHEN OATH   /   GODOT 4.6.3',$label,$warm,780,18)
            $draw.DrawString([string]$page.left,$label,$thin,15,50)
            $draw.DrawString([string]$page.right,$label,$thin,503,50)
            $y=77
            foreach($row in $page.rows) {
                $draw.DrawString([string]$row.label,$label,$warm,15,$y)
                $draw.DrawString([string]$row.note,$small,$thin,503,$y)
                $x=16
                foreach($file in $row.frames) {
                    if(-not ($file -match '^[a-zA-Z0-9_-]+$')){throw "Invalid frame name $file"}
                    $source = [System.Drawing.Image]::FromFile((Join-Path $Frames ($file+'.png')))
                    try {
                        if ($source.Width*9 -ne $source.Height*16) {throw "Unexpected ratio in $file"}
                        $draw.DrawImage($source,[System.Drawing.Rectangle]::new($x,($y+23),480,270))
                    } finally {
                        $source.Dispose()
                    }
                    $x+=488
                }
                $y+=308
            }
            $outFile = Join-Path $target.FullName ($page.name+'.png')
            $canvas.Save($outFile,[System.Drawing.Imaging.ImageFormat]::Png)
            Write-Output $page.name
        } finally {
            $draw.Dispose()
            $canvas.Dispose()
        }
    }
} finally {
    $label.Dispose()
    $small.Dispose()
    $heading.Dispose()
    $thin.Dispose()
    $warm.Dispose()
}
