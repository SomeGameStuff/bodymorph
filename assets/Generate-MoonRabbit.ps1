param([string]$Texconv = $env:NEFARAM_TEXCONV)
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath $Texconv -PathType Leaf)) { throw 'Supply the path to DirectXTex texconv.exe.' }
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot
$out = Join-Path $root 'Textures\Actors\Character\slavetats\BodymorphAlterations'
$preview = Join-Path $PSScriptRoot 'previews'
New-Item -ItemType Directory -Path $preview -Force | Out-Null
# Convert the isolated tattoo alpha to a pair of game overlays. Coordinates are
# calibrated on the 3BA outer thigh. U and V density differ here, especially at
# the hip crease. Keep this small UV island well clear of the torso and arm UVs.
if (!('MoonRabbitUV' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
public static class MoonRabbitUV {
    // Measured center and vertical slope across the thigh at each height.
    // U and V are in 1024-map units, ordered from bottom to top of the tattoo.
    static readonly double[] h = { 51, 53, 55, 57, 59, 61, 63, 65, 67, 69 };
    static readonly double[] u = { 151, 152, 153, 154, 155, 156, 158, 160, 163, 165 };
    static readonly double[] v = { 783, 770, 759, 749, 740, 730, 720, 708, 694, 681 };
    static readonly double[] tilt = { .02, .03, .08, .14, .14, .15, .14, .12, .1, .1 };
    static double Spark(double x, double y, double rx, double ry) {
        return Math.Pow(Math.Abs(x/rx),0.67) + Math.Pow(Math.Abs(y/ry),0.67) <= 1 ? 1 : 0;
    }
    static double Stars(double x, double z) {
        double a = Math.Abs(x);
        // Stars framing the ears, fading into a pair of dotted arcs.
        double ink = Spark(x, z-4.1, .52, .8) + Spark(a-3.9,z+.85,.52,.81)
                   + Spark(a-3.76,z+2.86,.27,.43) + Spark(x,z+6.24,.34,.42);
        for(int i=0; i<5; i++) {
            double theta = (.12+.07*i)*Math.PI;
            double dx=a-3.65*Math.Sin(theta), dy=z+2.62+3.33*Math.Cos(theta);
            double r=.09+.025*(i%2);
            if(dx*dx+dy*dy<r*r) return 1;
        }
        return Math.Min(ink,1);
    }
    public static void Bake(string path, string dir) {
        using(var art=new Bitmap(path))
        using(var moon=new Bitmap(2048,2048,PixelFormat.Format32bppArgb))
        using(var stars=new Bitmap(2048,2048,PixelFormat.Format32bppArgb)) {
            const int samples=6;
            for(int j=1364;j<1560;j++) for(int i=200;i<430;i++) {
                double alpha=0, light=0;
                for(int sy=0;sy<samples;sy++) for(int sx=0;sx<samples;sx++) {
                    double U=(i+(sx+.5)/samples)/2, V=(j+(sy+.5)/samples)/2;
                    int k=0;
                    while(k<h.Length-2 && V<v[k+1]-tilt[k+1]*(U-u[k+1])) k++;
                    double lo=v[k]-tilt[k]*(U-u[k]), hi=v[k+1]-tilt[k+1]*(U-u[k+1]);
                    double t=(lo-V)/(lo-hi);
                    double z=h[k]+t*(h[k+1]-h[k])-60;
                    double x=(U-u[k]-t*(u[k+1]-u[k]))/8.3;
                    int px=(int)((.5+x/9.0)*art.Width), py=(int)((.5-z/11.25)*art.Height);
                    if(px>=0&&py>=0&&px<art.Width&&py<art.Height) alpha+=art.GetPixel(px,py).A;
                    light+=Stars(x,z);
                }
                int ink=(int)Math.Round(alpha/(samples*samples));
                int glow=(int)Math.Round(255*light/(samples*samples));
                if(ink>0) moon.SetPixel(i,j,Color.FromArgb(ink,108,75,123));
                if(glow>0) stars.SetPixel(i,j,Color.FromArgb(glow,252,247,255));
            }
            moon.Save(System.IO.Path.Combine(dir,"rabbit_moon_mark.png"), ImageFormat.Png);
            stars.Save(System.IO.Path.Combine(dir,"rabbit_hip_stars.png"), ImageFormat.Png);
        }
    }
}
'@
}
[MoonRabbitUV]::Bake((Join-Path $PSScriptRoot 'MoonRabbit.png'),$preview)
foreach ($name in 'rabbit_moon_mark','rabbit_hip_stars') {
    & $Texconv -f BC7_UNORM -ft dds -m 0 -y -o $out (Join-Path $preview "$name.png")
    if ($LASTEXITCODE -ne 0) { throw "Texture conversion failed for $name" }
}
