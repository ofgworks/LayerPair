$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$profiles = 'C:/Program Files/Bambu Studio/resources/profiles/BBL'
function Read-Preset($kind, $name) {
    $custom = Get-Content -Raw -LiteralPath "$profiles/$kind/$name.json" | ConvertFrom-Json -AsHashtable
    $all = @{}
    if ($custom.inherits) { $all = Read-Preset $kind $custom.inherits }
    foreach ($included in $custom.include) {
        $template = Read-Preset $kind $included
        foreach ($key in $template.Keys) { $all[$key] = $template[$key] }
    }
    foreach ($key in $custom.Keys) {
        if ($key -notin @('inherits','include','type','name','from','setting_id','instantiation','description')) {
            $all[$key] = $custom[$key]
        }
    }
    return $all
}
$machine = 'Bambu Lab A1 0.4 nozzle'
$process = '0.20mm Standard @BBL A1'
$filament = 'Bambu PLA Basic @BBL A1'
$config = Read-Preset machine $machine
foreach ($preset in @((Read-Preset process $process), (Read-Preset filament $filament))) {
    foreach ($key in $preset.Keys) { $config[$key] = $preset[$key] }
}
$filamentPreset = Read-Preset filament $filament
foreach ($key in $filamentPreset.Keys) {
    if ($filamentPreset[$key] -is [array] -and $filamentPreset[$key].Count -eq 1) {
        $config[$key] = $filamentPreset[$key] + $filamentPreset[$key]
    }
}
$config.printer_settings_id = $machine
$config.print_settings_id = $process
$config.filament_settings_id = @($filament,$filament)
$config.filament_colour = @('#000000','#FFFFFF')
$config.filament_ids = @('GFA00','GFA00')
$config.flush_volumes_matrix = @('0','220','220','0')
$config.flush_volumes_vector = @('110','110','110','110')
$config.flush_multiplier = '1'
$config.curr_bed_type = 'Textured PEI Plate'
$config.layer_height = '0.2'
$config.initial_layer_print_height = '0.2'
$config.enable_prime_tower = '1'
$config.enable_support = '0'
$config.print_sequence = 'by layer'
$config.version = '02.05.00.00'
$configJson = $config | ConvertTo-Json -Depth 20
$ns = 'http://schemas.microsoft.com/3dmanufacturing/core/2015/02'
function New-Box($id, $width, $bottom, $top) {
    $coords = @(@(0,0,$bottom),@($width,0,$bottom),@($width,12,$bottom),@(0,12,$bottom),@(0,0,$top),@($width,0,$top),@($width,12,$top),@(0,12,$top))
    $faces = @('0 2 1','0 3 2','4 5 6','4 6 7','0 1 5','0 5 4','1 2 6','1 6 5','2 3 7','2 7 6','3 0 4','3 4 7')
    $verts = ($coords | ForEach-Object { '<vertex x="{0}" y="{1}" z="{2}"/>' -f $_[0],$_[1],$_[2] }) -join ''
    $tris = ($faces | ForEach-Object { $a = $_.Split(' '); '<triangle v1="{0}" v2="{1}" v3="{2}"/>' -f $a[0],$a[1],$a[2] }) -join ''
    return "<object id=`"$id`" type=`"model`"><mesh><vertices>$verts</vertices><triangles>$tris</triangles></mesh></object>"
}
function Add-Entry($zip, $name, $value) {
    $writer = [IO.StreamWriter]::new($zip.CreateEntry($name).Open(),[Text.UTF8Encoding]::new($false))
    try { $writer.Write($value) } finally { $writer.Dispose() }
}
$widths = @{ A = 12; B = 14; C = 16; D = 18 }
foreach ($pair in @('AC','BD','AB','CD')) {
    $objects = ''; $build = ''; $settings = ''; $instances = ''
    for ($i = 0; $i -lt 2; $i++) {
        $label = [string]$pair[$i]
        $first = if ($label -in @('A','C')) { 1 } else { 2 }
        $second = 3 - $first
        $low = 1 + 3*$i; $high = $low + 1; $parent = $low + 2
        $objects += New-Box $low $widths[$label] 0 1
        $objects += New-Box $high $widths[$label] 1 2
        $objects += "<object id=`"$parent`" type=`"model`"><components><component objectid=`"$low`"/><component objectid=`"$high`"/></components></object>"
        $x = if ($label -in @("A","D")) { 70 } else { 110 }
        $build += "<item objectid=`"$parent`" transform=`"1 0 0 0 1 0 0 0 1 $x 90 0`" printable=`"1`"/>"
        $settings += @"
<object id="$parent"><metadata key="name" value="$label"/><metadata key="extruder" value="$first"/>
<part id="$low" subtype="normal_part"><metadata key="name" value="lower"/><metadata key="extruder" value="$first"/></part>
<part id="$high" subtype="normal_part"><metadata key="name" value="upper"/><metadata key="extruder" value="$second"/></part></object>
"@
        $instances += "<model_instance><metadata key=`"object_id`" value=`"$parent`"/><metadata key=`"instance_id`" value=`"0`"/></model_instance>"
    }
    $zip = [IO.Compression.ZipArchive]::new([IO.File]::Open("$PSScriptRoot/$pair.3mf", 'Create'), 'Create')
    try {
        Add-Entry $zip '[Content_Types].xml' '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="model" ContentType="application/vnd.ms-package.3dmanufacturing-3dmodel+xml"/><Default Extension="config" ContentType="application/octet-stream"/></Types>'
        Add-Entry $zip '_rels/.rels' '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Target="/3D/3dmodel.model" Id="rel0" Type="http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel"/></Relationships>'
        Add-Entry $zip '3D/3dmodel.model' "<model unit=`"millimeter`" xmlns=`"$ns`" xmlns:BambuStudio=`"http://schemas.bambulab.com/package/2021`"><metadata name=`"Application`">BambuStudio-02.05.00.00</metadata><metadata name=`"BambuStudio:3mfVersion`">1</metadata><resources>$objects</resources><build>$build</build></model>"
        Add-Entry $zip 'Metadata/project_settings.config' $configJson
        Add-Entry $zip 'Metadata/model_settings.config' "<config>$settings<plate><metadata key=`"plater_id`" value=`"1`"/>$instances</plate></config>"
    } finally { $zip.Dispose() }
}


