$ErrorActionPreference = "Stop"

$Base = $env:GITHUB_WORKSPACE
if([string]::IsNullOrWhiteSpace($Base)) {
    throw "GITHUB_WORKSPACE is not set."
}
$Root = Join-Path $Base "ddnet-source"
$OverlayAudio = Join-Path $Base "overlay/hz/data/audio/vyistrel-t-34--dokumentalnaya-zapis.mp3"
$AudioDir = Join-Path $Root "data/audio"
$Mp3Path = Join-Path $AudioDir "vyistrel-t-34--dokumentalnaya-zapis.mp3"
$WvPath = Join-Path $AudioDir "vyistrel-t-34--dokumentalnaya-zapis.wv"
$ContentPaths = @(
    (Join-Path $Root "datasrc/content.py"),
    (Join-Path $Root "datasrc/seven/content.py")
)

if(-not (Test-Path $Root)) {
    throw "DDNet source folder not found: $Root"
}
if(-not (Test-Path $OverlayAudio)) {
    throw "T-34 MP3 source is missing from overlay: $OverlayAudio"
}
New-Item -ItemType Directory -Force -Path $AudioDir | Out-Null
Copy-Item $OverlayAudio $Mp3Path -Force

$Ffmpeg = Get-Command ffmpeg -ErrorAction SilentlyContinue
$Ffprobe = Get-Command ffprobe -ErrorAction SilentlyContinue
if(-not $Ffmpeg -or -not $Ffprobe) {
    throw "FFmpeg/FFprobe are unavailable. The setup-ffmpeg workflow step must run before this script."
}

$EncoderList = & $Ffmpeg.Source -hide_banner -encoders 2>&1
if($LASTEXITCODE -ne 0 -or -not ($EncoderList | Select-String -Pattern '\b wavpack\b')) {
    throw "The selected FFmpeg build does not provide the WavPack audio encoder."
}

# Validate the uploaded source before converting it.
$SourceProbeJson = & $Ffprobe.Source -v error -select_streams a:0 -show_entries "stream=codec_name,sample_fmt,sample_rate,channels,bits_per_raw_sample:format=duration" -of json $Mp3Path
if($LASTEXITCODE -ne 0) {
    throw "FFprobe could not inspect the uploaded T-34 MP3."
}
$SourceProbe = $SourceProbeJson | ConvertFrom-Json
if($SourceProbe.streams.Count -ne 1 -or $SourceProbe.streams[0].codec_name -ne "mp3") {
    throw "The uploaded laser sound is not a valid single-stream MP3."
}

# DDNet's data pipeline expects WavPack (.wv) source audio, not MP3.
# Lower the uploaded shot by 20% and repack into fixed 4096-sample frames;
# this avoids tiny tail frames being passed as the initial block size by some MP3 decoders.
& $Ffmpeg.Source -y -hide_banner -loglevel error -i $Mp3Path -map_metadata -1 -vn -af "volume=0.8,asetnsamples=n=4096:p=1" -sample_fmt s16p -c:a wavpack -compression_level 3 $WvPath
if($LASTEXITCODE -ne 0 -or -not (Test-Path $WvPath)) {
    throw "Failed to convert the T-34 MP3 to WavPack."
}

$ProbeJson = & $Ffprobe.Source -v error -select_streams a:0 -show_entries "stream=codec_name,sample_fmt,sample_rate,channels,bits_per_raw_sample:format=duration" -of json $WvPath
if($LASTEXITCODE -ne 0) {
    throw "FFprobe could not inspect the generated WavPack sound."
}
$Probe = $ProbeJson | ConvertFrom-Json
if($Probe.streams.Count -ne 1 -or $Probe.streams[0].codec_name -ne "wavpack") {
    throw "Generated sound is not a valid single-stream WavPack file."
}
if($Probe.streams[0].sample_fmt -ne "s16p" -or [int]$Probe.streams[0].bits_per_raw_sample -ne 16) {
    throw "DDNet laser audio must be 16-bit integer WavPack (s16p); got $($Probe.streams[0].sample_fmt), $($Probe.streams[0].bits_per_raw_sample)-bit."
}
$Duration = [double]::Parse([string]$Probe.format.duration, [Globalization.CultureInfo]::InvariantCulture)
if($Duration -le 0.0) {
    throw "Generated WavPack sound has an invalid duration."
}

# DDNet fires WEAPON_LASER through SOUND_LASER_FIRE and its laser-like
# shotgun beam through SOUND_SHOTGUN_FIRE. Use the same T-34 shot on both.
# Both native and legacy 0.7 protocols have independent sound tables.
$SoundMappings = @(
    @{
        Name = "laser_fire"
        Old = 'container.sounds.Add(SoundSet("laser_fire", FileList("audio/wp_laser_fire-%02d.wv", 3)))'
        New = 'container.sounds.Add(SoundSet("laser_fire", ["audio/vyistrel-t-34--dokumentalnaya-zapis.wv"]))'
    },
    @{
        Name = "shotgun_fire"
        Old = 'container.sounds.Add(SoundSet("shotgun_fire", FileList("audio/wp_shotty_fire-%02d.wv", 3)))'
        New = 'container.sounds.Add(SoundSet("shotgun_fire", ["audio/vyistrel-t-34--dokumentalnaya-zapis.wv"]))'
    }
)

foreach($ContentPath in $ContentPaths) {
    if(-not (Test-Path $ContentPath)) {
        throw "DDNet sound table is missing: $ContentPath"
    }
    $Content = [IO.File]::ReadAllText($ContentPath)
    foreach($Mapping in $SoundMappings) {
        if($Content.Contains($Mapping.New)) {
            Write-Host "$($Mapping.Name) already uses the T-34 sound in $ContentPath."
            continue
        }
        $First = $Content.IndexOf($Mapping.Old, [StringComparison]::Ordinal)
        if($First -lt 0 -or $Content.IndexOf($Mapping.Old, $First + $Mapping.Old.Length, [StringComparison]::Ordinal) -ge 0) {
            throw "Expected exactly one original $($Mapping.Name) SoundSet registration in $ContentPath."
        }
        $Content = $Content.Remove($First, $Mapping.Old.Length).Insert($First, $Mapping.New)
        Write-Host "Registered T-34 sound for $($Mapping.Name) in $ContentPath."
    }
    [IO.File]::WriteAllText($ContentPath, $Content, [Text.UTF8Encoding]::new($false))
}

# The MP3 stays in the GitHub overlay as the editable source; only the converted
# .wv file is needed in the temporary DDNet build tree.
Remove-Item $Mp3Path -Force

$SizeKb = [Math]::Round((Get-Item $WvPath).Length / 1KB, 1)
$DurationText = ([Math]::Round($Duration, 2)).ToString([Globalization.CultureInfo]::InvariantCulture)
$RateKhz = ([Math]::Round(([double]$Probe.streams[0].sample_rate) / 1000.0, 1)).ToString([Globalization.CultureInfo]::InvariantCulture)
$Channels = [int]$Probe.streams[0].channels
$SizeText = $SizeKb.ToString([Globalization.CultureInfo]::InvariantCulture)
Write-Host ("Registered T-34 laser shots: " + $DurationText + "s, " + $RateKhz + " kHz, " + $Channels + " channel(s), " + $SizeText + " KB WavPack.")
Write-Host "T-34 sound is registered for laser_fire and shotgun_fire in both native and legacy protocol tables."
