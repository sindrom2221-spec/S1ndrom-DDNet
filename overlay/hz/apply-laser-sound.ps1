$ErrorActionPreference = "Stop"

$Base = $env:GITHUB_WORKSPACE
if([string]::IsNullOrWhiteSpace($Base)) {
    throw "GITHUB_WORKSPACE is not set."
}
$Root = Join-Path $Base "ddnet-source"
$OverlayAudioDir = Join-Path $Base "overlay/hz/data/audio"
$OverlayLaserAudio = Join-Path $OverlayAudioDir "vyistrel-t-34--dokumentalnaya-zapis.mp3"
$OverlayGunAudio = Join-Path $OverlayAudioDir "1974d4b88ea40ba.mp3"
$AudioDir = Join-Path $Root "data/audio"
$LaserMp3Path = Join-Path $AudioDir "vyistrel-t-34--dokumentalnaya-zapis.mp3"
$GunMp3Path = Join-Path $AudioDir "1974d4b88ea40ba.mp3"
$LaserWvPath = Join-Path $AudioDir "vyistrel-t-34--dokumentalnaya-zapis.wv"
$GunWvPath = Join-Path $AudioDir "1974d4b88ea40ba.wv"
$ContentPaths = @(
    (Join-Path $Root "datasrc/content.py"),
    (Join-Path $Root "datasrc/seven/content.py")
)

if(-not (Test-Path $Root)) {
    throw "DDNet source folder not found: $Root"
}
foreach($SourcePath in @($OverlayLaserAudio, $OverlayGunAudio)) {
    if(-not (Test-Path $SourcePath)) {
        throw "Custom weapon MP3 source is missing: $SourcePath"
    }
}
New-Item -ItemType Directory -Force -Path $AudioDir | Out-Null
Copy-Item $OverlayLaserAudio $LaserMp3Path -Force
Copy-Item $OverlayGunAudio $GunMp3Path -Force

$Ffmpeg = Get-Command ffmpeg -ErrorAction SilentlyContinue
$Ffprobe = Get-Command ffprobe -ErrorAction SilentlyContinue
if(-not $Ffmpeg -or -not $Ffprobe) {
    throw "FFmpeg/FFprobe are unavailable. The setup-ffmpeg workflow step must run before this script."
}

$EncoderList = & $Ffmpeg.Source -hide_banner -encoders 2>&1
if($LASTEXITCODE -ne 0 -or -not ($EncoderList | Select-String -Pattern '\b wavpack\b')) {
    throw "The selected FFmpeg build does not provide the WavPack audio encoder."
}

function Convert-Mp3ToWavPack {
    param(
        [Parameter(Mandatory = $true)][string]$SourcePath,
        [Parameter(Mandatory = $true)][string]$OutputPath,
        [Parameter(Mandatory = $true)][string]$SoundLabel
    )

    $SourceProbeJson = & $Ffprobe.Source -v error -select_streams a:0 -show_entries "stream=codec_name,sample_fmt,sample_rate,channels,bits_per_raw_sample:format=duration" -of json $SourcePath
    if($LASTEXITCODE -ne 0) {
        throw "FFprobe could not inspect the $SoundLabel MP3."
    }
    $SourceProbe = $SourceProbeJson | ConvertFrom-Json
    if($SourceProbe.streams.Count -ne 1 -or $SourceProbe.streams[0].codec_name -ne "mp3") {
        throw "The $SoundLabel source is not a valid single-stream MP3."
    }

    # DDNet requires 16-bit integer WavPack files. Fixed-size frames also avoid
    # tiny MP3 tail frames being passed as the initial block size by some decoders.
    & $Ffmpeg.Source -y -hide_banner -loglevel error -i $SourcePath -map_metadata -1 -vn -af "asetnsamples=n=4096:p=1" -sample_fmt s16p -c:a wavpack -compression_level 3 $OutputPath
    if($LASTEXITCODE -ne 0 -or -not (Test-Path $OutputPath)) {
        throw "Failed to convert the $SoundLabel MP3 to WavPack."
    }

    $ProbeJson = & $Ffprobe.Source -v error -select_streams a:0 -show_entries "stream=codec_name,sample_fmt,sample_rate,channels,bits_per_raw_sample:format=duration" -of json $OutputPath
    if($LASTEXITCODE -ne 0) {
        throw "FFprobe could not inspect the generated $SoundLabel WavPack file."
    }
    $Probe = $ProbeJson | ConvertFrom-Json
    if($Probe.streams.Count -ne 1 -or $Probe.streams[0].codec_name -ne "wavpack") {
        throw "Generated $SoundLabel sound is not a valid single-stream WavPack file."
    }
    if($Probe.streams[0].sample_fmt -ne "s16p" -or [int]$Probe.streams[0].bits_per_raw_sample -ne 16) {
        throw "DDNet $SoundLabel audio must be 16-bit integer WavPack (s16p); got $($Probe.streams[0].sample_fmt), $($Probe.streams[0].bits_per_raw_sample)-bit."
    }
    $Duration = [double]::Parse([string]$Probe.format.duration, [Globalization.CultureInfo]::InvariantCulture)
    if($Duration -le 0.0) {
        throw "Generated $SoundLabel WavPack has an invalid duration."
    }

    return [PSCustomObject]@{
        Label = $SoundLabel
        Duration = $Duration
        SampleRate = [int]$Probe.streams[0].sample_rate
        Channels = [int]$Probe.streams[0].channels
        SizeKb = [Math]::Round((Get-Item $OutputPath).Length / 1KB, 1)
    }
}

function Set-SoundSetRegistration {
    param(
        [Parameter(Mandatory = $true)][string]$ContentPath,
        [Parameter(Mandatory = $true)][string]$Original,
        [Parameter(Mandatory = $true)][string]$Replacement,
        [Parameter(Mandatory = $true)][string]$SoundLabel
    )

    $Content = [IO.File]::ReadAllText($ContentPath)
    $OriginalCount = [regex]::Matches($Content, [regex]::Escape($Original)).Count
    $ReplacementCount = [regex]::Matches($Content, [regex]::Escape($Replacement)).Count

    if($OriginalCount -eq 1 -and $ReplacementCount -eq 0) {
        $Content = $Content.Replace($Original, $Replacement)
        [IO.File]::WriteAllText($ContentPath, $Content, [Text.UTF8Encoding]::new($false))
        Write-Host "$SoundLabel sound registered in $ContentPath."
    } elseif($OriginalCount -eq 0 -and $ReplacementCount -eq 1) {
        Write-Host "$SoundLabel sound is already registered in $ContentPath."
    } else {
        throw "Expected exactly one stock or custom $SoundLabel SoundSet registration in $ContentPath; stock=$OriginalCount custom=$ReplacementCount."
    }
}

$LaserInfo = Convert-Mp3ToWavPack -SourcePath $LaserMp3Path -OutputPath $LaserWvPath -SoundLabel "T-34 laser"
$GunInfo = Convert-Mp3ToWavPack -SourcePath $GunMp3Path -OutputPath $GunWvPath -SoundLabel "Gun"

# These are DDNet's native and legacy 0.7 sound tables. Replacing the SoundSet
# keeps the stock sound ID, so the existing predicted/server fire events still work.
$OldLaserSound = 'container.sounds.Add(SoundSet("laser_fire", FileList("audio/wp_laser_fire-%02d.wv", 3)))'
$NewLaserSound = 'container.sounds.Add(SoundSet("laser_fire", ["audio/vyistrel-t-34--dokumentalnaya-zapis.wv"]))'
$OldGunSound = 'container.sounds.Add(SoundSet("gun_fire", FileList("audio/wp_gun_fire-%02d.wv", 3)))'
$NewGunSound = 'container.sounds.Add(SoundSet("gun_fire", ["audio/1974d4b88ea40ba.wv"]))'

foreach($ContentPath in $ContentPaths) {
    if(-not (Test-Path $ContentPath)) {
        throw "DDNet sound table is missing: $ContentPath"
    }
    Set-SoundSetRegistration -ContentPath $ContentPath -Original $OldLaserSound -Replacement $NewLaserSound -SoundLabel "T-34 laser"
    Set-SoundSetRegistration -ContentPath $ContentPath -Original $OldGunSound -Replacement $NewGunSound -SoundLabel "Gun"
}

# The MP3s remain as editable overlay sources; only validated WavPack files are
# staged in the temporary DDNet source tree and packaged with the client.
Remove-Item -Path @($LaserMp3Path, $GunMp3Path) -Force

foreach($Info in @($LaserInfo, $GunInfo)) {
    $DurationText = ([Math]::Round($Info.Duration, 2)).ToString([Globalization.CultureInfo]::InvariantCulture)
    $RateKhz = ([Math]::Round($Info.SampleRate / 1000.0, 1)).ToString([Globalization.CultureInfo]::InvariantCulture)
    $SizeText = ([double]$Info.SizeKb).ToString([Globalization.CultureInfo]::InvariantCulture)
    Write-Host ("Registered " + $Info.Label + " sound: " + $DurationText + "s, " + $RateKhz + " kHz, " + $Info.Channels + " channel(s), " + $SizeText + " KB WavPack.")
}
Write-Host "Custom sounds use DDNet's regular SOUND_LASER_FIRE and SOUND_GUN_FIRE events and weapon sound channels."
