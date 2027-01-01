# SPDX-License-Identifier: AGPL-3.0-only
# Deploys locally built workshop assemblies into one existing offline SoloStone installation.
[CmdletBinding()]
param(
    [ValidateSet('Check','Install','Verify','Uninstall')][string]$Action='Check',
    [string]$Root=(Join-Path $env:LOCALAPPDATA 'SoloStone'),
    [string]$Build
)
$ErrorActionPreference='Stop'
try { [Diagnostics.Process]::GetCurrentProcess().PriorityClass='BelowNormal' } catch {}
$utf8=[Text.UTF8Encoding]::new($false)
$version='0.8.1'
$revision='0ffe314546a780b715fdbe7841fa9ce1da7858e3'
$pluginNames=@('SoloStone.Plugin.dll','SabberStoneCore.dll')
$inputNames=@('plugins/SoloStone.Plugin.dll','plugins/SabberStoneCore.dll','plugins/DuelPanel.dll',
              'config/display.tsv','config/catalog27.tsv','config/treasures.tsv','config/ai27.tsv','config/ideas.tsv')
$recoveryName='workshop-1.1-recovery'

function Require([bool]$condition,[string]$message) {
    if(!$condition){throw $message}
}
function Full([string]$path) { return [IO.Path]::GetFullPath($path).TrimEnd('\','/') }
function Hash([string]$path) {
    Require (Test-Path -LiteralPath $path -PathType Leaf) "Missing file: $path"
    return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToUpperInvariant()
}
function SameHash([string]$path,[string]$expected) {
    return (Test-Path -LiteralPath $path -PathType Leaf) -and ((Hash $path) -eq $expected.ToUpperInvariant())
}
function NoLinks([string]$path) {
    $item=Get-Item -LiteralPath $path -Force -ErrorAction Stop
    Require (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0) "Linked path is refused: $path"
}
function NoLinkedAncestors([string]$path) {
    $cursor=Full $path
    while($cursor) {
        if(Test-Path -LiteralPath $cursor){NoLinks $cursor}
        $parent=[IO.Directory]::GetParent($cursor)
        if(!$parent){break}
        $cursor=$parent.FullName
    }
}
function GuardPath([string]$path,[string]$anchor) {
    $full=Full $path
    $base=Full $anchor
    Require ($full.StartsWith($base+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) "Path escapes expected root: $path"
    $cursor=$full
    while($cursor.Length -ge $base.Length){
        if(Test-Path -LiteralPath $cursor){NoLinks $cursor}
        if($cursor.Equals($base,[StringComparison]::OrdinalIgnoreCase)){break}
        $next=Split-Path -Parent $cursor
        if(!$next -or $next -eq $cursor){break}
        $cursor=$next
    }
    return $full
}
function WriteJson([string]$path,$data) {
    $tmp="$path.workshop11-$([guid]::NewGuid().ToString('N')).pending"
    try {
        [IO.File]::WriteAllText($tmp,($data|ConvertTo-Json -Depth 40 -Compress),$utf8)
        Move-Item -LiteralPath $tmp -Destination $path -Force
    } finally {
        if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}
    }
}
function CopyAtomic([string]$from,[string]$to) {
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $to))
    $tmp="$to.workshop11-$([guid]::NewGuid().ToString('N')).pending"
    try {
        Copy-Item -LiteralPath $from -Destination $tmp -Force
        Require ((Hash $tmp) -eq (Hash $from)) "Copy verification failed: $to"
        Move-Item -LiteralPath $tmp -Destination $to -Force
    } finally {
        if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}
    }
}
function ValidateJournalTargets($result,[bool]$requireOutput) {
    # A modified journal must never redirect recovery into saves or other files.
    $allowed=@(
        'client|BepInEx/plugins/SoloStone.Plugin.dll',
        "root|$script:appFolder/payload/BepInEx/plugins/SoloStone.Plugin.dll",
        'client|BepInEx/plugins/SabberStoneCore.dll',
        "root|$script:appFolder/payload/BepInEx/plugins/SabberStoneCore.dll",
        'client|BepInEx/plugins/DuelPanel.dll',
        'client|BepInEx/config/SoloPanel/display.tsv',
        'client|BepInEx/config/SoloPanel/catalog27.tsv',
        'client|BepInEx/config/SoloPanel/treasures.tsv',
        'client|BepInEx/config/SoloPanel/ai27.tsv',
        'client|BepInEx/config/SoloPanel/ideas.tsv',
        'root|install.json',
        "root|$script:appFolder/payload.json"
    )
    $actual=@($result.targets|ForEach-Object { "$($_.space)|$($_.relative)" })
    Require ($result.backupComplete -eq $true -and
             $actual.Count -eq $allowed.Count -and
             @(Compare-Object $actual $allowed).Count -eq 0 -and
             @($actual|Select-Object -Unique).Count -eq $allowed.Count) 'Recovery journal target list changed or incomplete'
    foreach($entry in @($result.targets)){
        Require ($entry.existed -is [bool]) 'Recovery journal has an invalid presence record'
        if($requireOutput){Require ($entry.deployed -match '^[a-fA-F0-9]{64}$') 'Recovery journal has an invalid output digest'}
        if($entry.existed){Require ($entry.original -match '^[a-fA-F0-9]{64}$') 'Recovery journal has an invalid original digest'}
    }
}
function GetJournal([string]$folder) {
    $path=Join-Path $folder 'journal.json'
    if(!(Test-Path -LiteralPath $path)){return $null}
    GuardPath $path $script:installRoot|Out-Null
    $result=Get-Content -LiteralPath $path -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
    Require ($result.schema -eq 1 -and $result.installId -eq $script:installId) 'Recovery journal belongs to another installation'
    if($result.state -eq 'Prepared' -or $result.state -eq 'RolledBack'){return $result}
    ValidateJournalTargets $result $true
    return $result
}
function SaveJournal([string]$folder,$data) {
    WriteJson (Join-Path $folder 'journal.json') $data
}
function Restore($journal,[string]$folder,[bool]$strict) {
    ValidateJournalTargets $journal $strict
    if($strict) {
        # Validate the complete set before changing even the first file.
        foreach($entry in @($journal.targets)) {
            $anchor=if($entry.space -eq 'root'){$script:installRoot}
                    elseif($entry.space -eq 'client'){$script:clientRoot}
                    else{throw 'Invalid journal path space'}
            $path=GuardPath (Join-Path $anchor $entry.relative) $anchor
            Require (SameHash $path $entry.deployed) "Installed file changed since deployment: $path"
            if($entry.existed) {
                $backup=GuardPath (Join-Path $folder ("originals/"+$entry.space+"/"+$entry.relative)) $script:installRoot
                Require (SameHash $backup $entry.original) "Recovery copy damaged: $backup"
            }
        }
    }
    foreach($entry in @($journal.targets)) {
        $path=if($entry.space -eq 'root'){Join-Path $script:installRoot $entry.relative}
              elseif($entry.space -eq 'client'){Join-Path $script:clientRoot $entry.relative}
              else{throw 'Invalid journal path space'}
        $anchor=if($entry.space -eq 'root'){$script:installRoot}else{$script:clientRoot}
        GuardPath $path $anchor|Out-Null
        $backup=Join-Path $folder ("originals/"+$entry.space+"/"+$entry.relative)
        GuardPath $backup $script:installRoot|Out-Null
        if($entry.existed){
            Require (SameHash $backup $entry.original) "Recovery copy damaged: $backup"
            CopyAtomic $backup $path
        } else {
            if(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path -Force}
        }
    }
}
function ValidateRecoveryCopies($journal,[string]$folder) {
    ValidateJournalTargets $journal ($journal.state -in @('Installed','Uninstalled'))
    foreach($entry in @($journal.targets)) {
        if($entry.existed) {
            $copy=GuardPath (Join-Path $folder ("originals/"+$entry.space+"/"+$entry.relative)) $script:installRoot
            Require (SameHash $copy $entry.original) "Recovery copy damaged: $copy"
        }
    }
}
function ConfirmClientUpgrade([string]$before,[string]$live) {
    # SoloStone's "Update client copy" rewrites install.json after uninstall.
    # Require the same installation, launcher and payload. Only the four
    # fields owned by ClientUpgrade can differ. Never rewrite the old journal.
    $oldText=[IO.File]::ReadAllText($before)
    $newText=[IO.File]::ReadAllText($live)
    $oldRecord=$oldText|ConvertFrom-Json -AsHashtable
    $newRecord=$newText|ConvertFrom-Json -AsHashtable
    $oldNode=[System.Text.Json.Nodes.JsonNode]::Parse($oldText)
    $newNode=[System.Text.Json.Nodes.JsonNode]::Parse($newText)
    foreach($key in 'clientVersion','source','files','identityFiles') {
        Require ($oldNode.Remove($key) -and $newNode.Remove($key)) 'Incomplete client update record'
    }
    Require ([System.Text.Json.Nodes.JsonNode]::DeepEquals($oldNode,$newNode)) 'Unexpected installation metadata change after rollback'
    $asm='Hearthstone_Data/Managed/Assembly-CSharp.dll'
    Require ($oldRecord.clientVersion -eq '37.0.0' -and $newRecord.clientVersion -eq '37.2.0' -and
             $oldRecord.files[$asm] -eq '2408c5eae3d5ab083b8b290a7278147159e79a3c6e72e1d922ef44028ed16afb' -and
             $newRecord.files[$asm] -eq '65e8b8e52c0cf9a62da3c9e649dfd470dbb3b1d64ba9f2fe772245b7e9b60b88') 'Unexpected client update after rollback'
    Require ([IO.Path]::IsPathFullyQualified($newRecord.source) -and
             (Full $newRecord.source) -ne $script:installRoot -and
             (Full $newRecord.source) -ne $script:clientRoot) 'Invalid client update source'
    foreach($group in 'files','identityFiles'){
        $keys=@($oldRecord[$group].Keys)
        Require ($keys.Count -gt 0 -and @(Compare-Object $keys @($newRecord[$group].Keys)).Count -eq 0) 'Incomplete client update inventory'
        foreach($key in $keys){
            $file=GuardPath (Join-Path $script:clientRoot $key) $script:clientRoot
            Require (SameHash $file $newRecord[$group][$key]) "Changed client update file: $key"
        }
    }
    $db=GuardPath (Join-Path $script:clientRoot 'Data/Win/dbf.unity3d') $script:clientRoot
    Require (SameHash $db 'f453ff57a2e7f3f613378621e678ea2a5f8f23e2d2f61ac3e3f9c80df1345b42') 'Unexpected card database after client update'
    'PASS recognized SoloStone client update after workshop rollback'
}
function ArchiveClosedRecovery($journal,[string]$folder) {
    Require ($journal.state -in @('Uninstalled','RolledBack')) 'Recovery is not closed'
    ValidateRecoveryCopies $journal $folder
    $expected=[Collections.Generic.List[string]]::new()
    $expected.Add('journal.json')
    foreach($entry in @($journal.targets)) {
        $anchor=if($entry.space -eq 'client'){$script:clientRoot}else{$script:installRoot}
        $live=GuardPath (Join-Path $anchor $entry.relative) $anchor
        if($entry.existed) {
            if(!(SameHash $live $entry.original)) {
                Require ($journal.state -eq 'Uninstalled' -and $entry.space -eq 'root' -and $entry.relative -eq 'install.json') "Original file changed after rollback: $live"
                $originalRecord=GuardPath (Join-Path $folder 'originals/root/install.json') $script:installRoot
                ConfirmClientUpgrade $originalRecord $live
            }
            $expected.Add("originals/$($entry.space)/$($entry.relative)")
        } else {
            Require (!(Test-Path -LiteralPath $live)) "New file remains after rollback: $live"
        }
        if($journal.state -eq 'Uninstalled') {
            $copy=GuardPath (Join-Path $folder ("deployed/"+$entry.space+"/"+$entry.relative)) $script:installRoot
            Require (SameHash $copy $entry.deployed) "Deployed recovery copy damaged: $copy"
            $expected.Add("deployed/$($entry.space)/$($entry.relative)")
        }
    }
    $items=@(Get-ChildItem -LiteralPath $folder -Force -Recurse)
    foreach($item in $items){NoLinks $item.FullName}
    $actual=@($items|Where-Object {!$_.PSIsContainer}|ForEach-Object {[IO.Path]::GetRelativePath($folder,$_.FullName).Replace('\','/')})
    Require ($actual.Count -eq $expected.Count -and @(Compare-Object $actual $expected).Count -eq 0) 'Recovery folder contains unrecognized files'
    $archive=GuardPath (Join-Path $script:installRoot ("workshop-1.1-recovery-closed-"+[DateTime]::UtcNow.ToString('yyyyMMddHHmmss')+'-'+[guid]::NewGuid().ToString('N'))) $script:installRoot
    Require (!(Test-Path -LiteralPath $archive)) 'Recovery archive destination exists'
    Move-Item -LiteralPath $folder -Destination $archive
    Require (Test-Path -LiteralPath (Join-Path $archive 'journal.json')) 'Recovery archive move did not complete'
}
function CheckRunning([string]$install,[string]$client) {
    # A running client or launcher may load DLLs while they are being replaced.
    # Refuse any matching process when its path cannot be inspected. This is
    # intentionally conservative on machines with several Hearthstone copies.
    foreach($process in @(Get-Process -Name 'Hearthstone','SoloStone' -ErrorAction SilentlyContinue)) {
        $file=$null
        try {$file=$process.Path} catch {}
        if(!$file -or ($script:appFolder -eq 'workshop-launcher-081' -and $process.ProcessName -eq 'SoloStone') -or $file.StartsWith($install+'\',[StringComparison]::OrdinalIgnoreCase) -or
           $file.StartsWith($client+'\',[StringComparison]::OrdinalIgnoreCase)){
            throw "Close the offline game or launcher first: $($process.ProcessName)"
        }
    }
}

$script:installRoot=Full $Root
Require (Test-Path -LiteralPath $installRoot -PathType Container) "SoloStone installation root missing: $installRoot"
NoLinkedAncestors $installRoot
$lockMutex=$null
$lockHeld=$false
if($Action -in @('Install','Uninstall')){
    $rootDigest=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($utf8.GetBytes($installRoot.ToUpperInvariant())))
    $lockMutex=[Threading.Mutex]::new($false,("Local\SoloStoneWorkshop11_"+$rootDigest))
    try {$lockHeld=$lockMutex.WaitOne(0)} catch [Threading.AbandonedMutexException] {$lockHeld=$true}
    if(!$lockHeld){$lockMutex.Dispose();throw 'Another workshop deployment is active for this installation'}
}
try {
foreach($pending in 'install.pending.json','state/client-backup.pending.json','updates/journal.json') {
    $pendingPath=GuardPath (Join-Path $installRoot $pending) $installRoot
    Require (!(Test-Path -LiteralPath $pendingPath)) "Pending SoloStone update. Finish it in the original launcher before continuing: $pending"
}
$installFile=GuardPath (Join-Path $installRoot 'install.json') $installRoot
$standardApp=GuardPath (Join-Path $installRoot 'app') $installRoot
$script:appFolder=if(Test-Path -LiteralPath $standardApp){'app'}else{'workshop-launcher-081'}
$portable=$appFolder -eq 'workshop-launcher-081'
$ownership=if($portable){'.workshop-install-id'}else{'.solostone-app'}
$appMarker=GuardPath (Join-Path $installRoot "$appFolder/$ownership") $installRoot
$appPayloadFile=GuardPath (Join-Path $installRoot "$appFolder/payload.json") $installRoot
$releaseFile=GuardPath (Join-Path $installRoot "$appFolder/release.json") $installRoot
if($portable) {
    $portableExe=GuardPath (Join-Path $installRoot "$appFolder/SoloStone.exe") $installRoot
    Require (SameHash $portableExe '08725eb1bbf028169f859d057316327eaddc866231597379e0e3ab57b96c2b48') '请通过一键启动准备并校验工坊专用启动器，原解压版文件不受影响。'
}
$install=Get-Content -LiteralPath $installFile -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
$release=Get-Content -LiteralPath $releaseFile -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
$appPayload=Get-Content -LiteralPath $appPayloadFile -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
Require ($install.schema -eq 2 -and $install.releaseVersion -eq $version -and
         $install.payload.schema -eq 1 -and $install.payload.sourceRevision -eq $revision -and
         $release.version -eq $version -and $release.sourceRevision -eq $revision) 'Unsupported SoloStone release'
Require ((Full $install.root) -eq $installRoot) 'Install root mismatch'
Require ($install.installId -match '^[a-f0-9]{32}$') 'Invalid install identity'
$script:installId=$install.installId
Require ((Get-Content -LiteralPath $appMarker -Raw -Encoding utf8).Trim() -eq $installId) 'Launcher marker mismatch'
$protectionMarker=GuardPath (Join-Path $installRoot 'state/appcontainer.id') $installRoot
Require (Test-Path -LiteralPath $protectionMarker -PathType Leaf) 'AppContainer protection is required. Select it in the SoloStone launcher before installing; this script does not change protection'
$protectionBytes=[IO.File]::ReadAllBytes($protectionMarker)
Require ($protectionBytes.Length -eq 32 -and [Text.Encoding]::ASCII.GetString($protectionBytes) -ceq $installId) 'AppContainer protection marker is invalid. Recheck protection in the SoloStone launcher'
$script:clientRoot=Full $install.clientPath
Require ($clientRoot -ne $installRoot -and $clientRoot -ne (Full $install.source)) 'Client path is not an isolated copy'
Require (Test-Path -LiteralPath $clientRoot -PathType Container) 'Offline client copy missing'
NoLinkedAncestors $clientRoot
$clientMarker=GuardPath (Join-Path $clientRoot '.solostone-client') $clientRoot
Require ((Get-Content -LiteralPath $clientMarker -Raw -Encoding utf8).Trim() -eq $installId) 'Client marker mismatch'
Require ((Full (Join-Path $installRoot $appFolder)) -ne $clientRoot) 'Invalid client root'

foreach($entry in $install.identityFiles.GetEnumerator()) {
    $path=GuardPath (Join-Path $clientRoot $entry.Key) $clientRoot
    Require (SameHash $path $entry.Value) "Game copy identity changed: $($entry.Key)"
}
foreach($name in $pluginNames) {
    $rel="BepInEx/plugins/$name"
    $clientFile=GuardPath (Join-Path $clientRoot $rel) $clientRoot
    $payloadFile=GuardPath (Join-Path $installRoot ("$appFolder/payload/"+$rel)) $installRoot
    $expected=$install.payload.files[$rel]
    Require ($expected -and $expected -eq $appPayload.files[$rel] -and
             $expected -eq $(if($name -eq 'SabberStoneCore.dll'){$install.payload.engineSha256}else{$install.payload.pluginSha256}) -and
             $expected -eq $(if($name -eq 'SabberStoneCore.dll'){$appPayload.engineSha256}else{$appPayload.pluginSha256})) "Manifest mismatch: $name"
    Require (SameHash $clientFile $expected) "Client plugin drift: $name"
    Require (SameHash $payloadFile $expected) "Launcher payload drift: $name"
}
$offlineRel='client.config'
Require ($install.payload.files[$offlineRel] -eq $appPayload.files[$offlineRel] -and
         (SameHash (GuardPath (Join-Path $clientRoot $offlineRel) $clientRoot) $install.payload.files[$offlineRel])) 'Offline client configuration changed'
foreach($rel in @($install.files.Keys)){
    $path=GuardPath (Join-Path $clientRoot $rel) $clientRoot
    Require (SameHash $path $install.files[$rel]) "Client game copy changed: $rel"
}
$clientPlugins=GuardPath (Join-Path $clientRoot 'BepInEx/plugins') $clientRoot
$extra=@(Get-ChildItem -LiteralPath $clientPlugins -File -Filter '*.dll'|Where-Object Name -NotIn @('SoloStone.Plugin.dll','SabberStoneCore.dll','DuelPanel.dll'))
Require ($extra.Count -eq 0) "Unrecognized client plugins: $($extra.Name -join ', ')"
$appPlugins=GuardPath (Join-Path $installRoot "$appFolder/payload/BepInEx/plugins") $installRoot
$appExtra=@(Get-ChildItem -LiteralPath $appPlugins -File -Filter '*.dll'|Where-Object Name -NotIn $pluginNames)
Require ($appExtra.Count -eq 0) "Unrecognized launcher payload plugins: $($appExtra.Name -join ', ')"

$recovery=GuardPath (Join-Path $installRoot $recoveryName) $installRoot
$journal=GetJournal $recovery
if($journal -and $journal.state -notin @('Installed','Uninstalled','RolledBack')){
    throw "Incomplete prior deployment. Inspect recovery journal: $recovery"
}
if($Action -eq 'Check' -and !$Build) {
    "PASS SoloStone $version offline identity, launcher payload and client copy"
    if($journal){"Recovery state: $($journal.state)"}
    return
}
if($Action -eq 'Uninstall') {
    Require ($journal -and $journal.state -eq 'Installed') 'No installed workshop deployment journal'
    CheckRunning $installRoot $clientRoot
    $staging=GuardPath (Join-Path $recovery 'deployed') $installRoot
    foreach($entry in @($journal.targets)){
        $anchor=if($entry.space -eq 'client'){$clientRoot}else{$installRoot}
        $live=GuardPath (Join-Path $anchor $entry.relative) $anchor
        Require (SameHash $live $entry.deployed) "Installed file changed since deployment: $live"
        if($entry.existed){
            $backup=GuardPath (Join-Path $recovery ("originals/"+$entry.space+"/"+$entry.relative)) $installRoot
            Require (SameHash $backup $entry.original) "Recovery copy damaged: $backup"
        }
        $copy=GuardPath (Join-Path $staging ($entry.space+"/"+$entry.relative)) $installRoot
        CopyAtomic $live $copy
    }
    try{
        Restore $journal $recovery $true
        $journal.state='Uninstalled'
        SaveJournal $recovery $journal
    } catch {
        $problem=$_.Exception.Message
        try{
            foreach($entry in @($journal.targets)){
                $anchor=if($entry.space -eq 'client'){$clientRoot}else{$installRoot}
                $live=GuardPath (Join-Path $anchor $entry.relative) $anchor
                $copy=GuardPath (Join-Path $staging ($entry.space+"/"+$entry.relative)) $installRoot
                Require (SameHash $copy $entry.deployed) "Cannot recover deployed file: $copy"
                CopyAtomic $copy $live
            }
            $journal.state='Installed'
            SaveJournal $recovery $journal
            throw "Uninstall failed and deployment was restored: $problem"
        } catch {
            if($_.Exception.Message -like 'Uninstall failed and deployment was restored*'){throw}
            throw "Uninstall failed. Keep $recovery for manual recovery. First error: $problem. Recovery error: $($_.Exception.Message)"
        }
    }
    "PASS workshop files restored from $recovery"
    return
}
Require ($Build -and (Test-Path -LiteralPath $Build -PathType Container)) 'Build directory required'
$buildRoot=Full $Build
NoLinkedAncestors $buildRoot
$manifestPath=GuardPath (Join-Path $buildRoot 'build-manifest.json') $buildRoot
$manifest=Get-Content -LiteralPath $manifestPath -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
Require ($manifest.schema -eq 1 -and $manifest.baseline -and $manifest.files) 'Invalid build manifest'
Require (@($manifest.files.Keys).Count -eq $inputNames.Count) 'Build manifest must list exactly eight files'
foreach($relative in $inputNames){
    $wanted=$manifest.files[$relative]
    Require ($wanted -match '^[a-fA-F0-9]{64}$') "Missing output digest: $relative"
    $source=GuardPath (Join-Path $buildRoot $relative) $buildRoot
    Require (SameHash $source $wanted) "Built file changed: $relative"
}
foreach($name in $pluginNames){
    Require (@($manifest.baseline[$name]).Count -gt 0) "Missing accepted baseline for $name"
    foreach($digest in @($manifest.baseline[$name])){
        Require ($digest -match '^[a-fA-F0-9]{64}$') "Bad baseline digest for $name"
    }
}
$targetSpecs=[Collections.Generic.List[hashtable]]::new()
foreach($name in $pluginNames){
    $targetSpecs.Add(@{space='client';relative="BepInEx/plugins/$name";source="plugins/$name"})
    $targetSpecs.Add(@{space='root';relative="$appFolder/payload/BepInEx/plugins/$name";source="plugins/$name"})
}
$targetSpecs.Add(@{space='client';relative='BepInEx/plugins/DuelPanel.dll';source='plugins/DuelPanel.dll'})
foreach($name in @('display.tsv','catalog27.tsv','treasures.tsv','ai27.tsv','ideas.tsv')){
    $targetSpecs.Add(@{space='client';relative="BepInEx/config/SoloPanel/$name";source="config/$name"})
}
foreach($meta in @('install.json',"$appFolder/payload.json")){
    $targetSpecs.Add(@{space='root';relative=$meta;source=$null})
}
$isCurrent=$true
foreach($spec in $targetSpecs|Where-Object source){
    $anchor=if($spec.space -eq 'client'){$clientRoot}else{$installRoot}
    $path=GuardPath (Join-Path $anchor $spec.relative) $anchor
    if(!(SameHash $path $manifest.files[$spec.source])){$isCurrent=$false}
}
if($Action -eq 'Verify') {
    Require ($isCurrent) 'Installed workshop files differ from this build'
    Require ($journal -and $journal.state -eq 'Installed') 'Installed files have no matching rollback journal'
    foreach($entry in @($journal.targets)){
        $anchor=if($entry.space -eq 'client'){$clientRoot}else{$installRoot}
        $path=GuardPath (Join-Path $anchor $entry.relative) $anchor
        Require (SameHash $path $entry.deployed) "Installed file changed: $($entry.relative)"
    }
    ValidateRecoveryCopies $journal $recovery
    "PASS workshop build, installed files and rollback journal"
    return
}
if($Action -eq 'Check') {
    "PASS SoloStone $version installation and workshop build inputs"
    "Build is current: $isCurrent"
    return
}
if($journal -and $journal.state -eq 'Installed'){
    Require ($isCurrent) 'Another workshop build is installed. Uninstall it before changing versions'
    foreach($entry in @($journal.targets)){
        $anchor=if($entry.space -eq 'client'){$clientRoot}else{$installRoot}
        Require (SameHash (GuardPath (Join-Path $anchor $entry.relative) $anchor) $entry.deployed) "Installed file drift: $($entry.relative)"
    }
    ValidateRecoveryCopies $journal $recovery
    'PASS workshop already installed with matching build'
    return
}
foreach($name in $pluginNames) {
    $actual=Hash (Join-Path $clientPlugins $name)
    Require ($actual -in @($manifest.baseline[$name])) "Unsupported installed baseline: $name"
}
if(Test-Path -LiteralPath (Join-Path $clientPlugins 'DuelPanel.dll')){
    throw 'Existing DuelPanel without a workshop recovery journal needs separate migration'
}
CheckRunning $installRoot $clientRoot
if(Test-Path -LiteralPath $recovery){
    Require ($null -ne $journal) "Recovery folder has no valid journal: $recovery"
    ArchiveClosedRecovery $journal $recovery
}
# Stage backups separately. A failed read or a full disk must not occupy the
# active journal path. The live installation is untouched until promotion.
$staging=GuardPath (Join-Path $installRoot ($recoveryName+'-preparing-'+[guid]::NewGuid().ToString('N'))) $installRoot
Require (!(Test-Path -LiteralPath $staging)) 'Backup staging folder exists'
[void][IO.Directory]::CreateDirectory($staging)
$promoted=$false
$record=@{schema=1;installId=$installId;state='Prepared';backupComplete=$false;createdUtc=[DateTime]::UtcNow.ToString('o');targets=@()}
try {
    foreach($spec in $targetSpecs){
        $anchor=if($spec.space -eq 'client'){$clientRoot}else{$installRoot}
        $path=GuardPath (Join-Path $anchor $spec.relative) $anchor
        Require (!(Test-Path -LiteralPath $path -PathType Container)) "Expected file path, got directory: $path"
        $exists=Test-Path -LiteralPath $path -PathType Leaf
        $original=if($exists){Hash $path}else{$null}
        $entry=@{space=$spec.space;relative=$spec.relative;existed=$exists;original=$original;deployed=$null}
        if($exists){
            $backup=GuardPath (Join-Path $staging ("originals/"+$spec.space+"/"+$spec.relative)) $installRoot
            CopyAtomic $path $backup
            Require (SameHash $backup $original) "Backup verification failed: $path"
        }
        $record.targets+=,$entry
    }
    $record.backupComplete=$true
    ValidateJournalTargets $record $false
    SaveJournal $staging $record
    ValidateRecoveryCopies $record $staging
    CheckRunning $installRoot $clientRoot
    foreach($entry in @($record.targets)){
        $anchor=if($entry.space -eq 'client'){$clientRoot}else{$installRoot}
        $live=GuardPath (Join-Path $anchor $entry.relative) $anchor
        if($entry.existed){Require (SameHash $live $entry.original) "Source changed during backup: $live"}
        else {Require (!(Test-Path -LiteralPath $live)) "File appeared during backup: $live"}
    }
    Require ((Resolve-Path -LiteralPath $staging).Path -eq $staging -and
             (Split-Path -Parent $staging) -eq $installRoot -and
             (Split-Path -Parent $recovery) -eq $installRoot -and
             !(Test-Path -LiteralPath $recovery)) 'Unsafe recovery destination'
    foreach($item in @(Get-ChildItem -LiteralPath $staging -Recurse -Force)){NoLinks $item.FullName}
    [IO.Directory]::Move($staging,$recovery)
    $promoted=$true
    foreach($spec in $targetSpecs|Where-Object source){
        $anchor=if($spec.space -eq 'client'){$clientRoot}else{$installRoot}
        $path=GuardPath (Join-Path $anchor $spec.relative) $anchor
        CopyAtomic (Join-Path $buildRoot $spec.source) $path
        Require (SameHash $path $manifest.files[$spec.source]) "Installed file verification failed: $path"
    }
    $newEngine=$manifest.files['plugins/SabberStoneCore.dll'].ToUpperInvariant()
    $newPlugin=$manifest.files['plugins/SoloStone.Plugin.dll'].ToUpperInvariant()
    foreach($data in @($install.payload,$appPayload)){
        $data.engineSha256=$newEngine
        $data.pluginSha256=$newPlugin
        $data.files['BepInEx/plugins/SabberStoneCore.dll']=$newEngine
        $data.files['BepInEx/plugins/SoloStone.Plugin.dll']=$newPlugin
    }
    WriteJson $appPayloadFile $appPayload
    WriteJson $installFile $install
    foreach($entry in @($record.targets)){
        $anchor=if($entry.space -eq 'client'){$clientRoot}else{$installRoot}
        $entry.deployed=Hash (Join-Path $anchor $entry.relative)
    }
    $record.state='Installed'
    SaveJournal $recovery $record
    'PASS workshop installed with verified local rollback'
} catch {
    $problem=$_.Exception.Message
    if(!$promoted){throw "Backup preparation failed. No live files were written. You can retry. Staging: $staging. Error: $problem"}
    try {
        if($record.backupComplete){Restore $record $recovery $false}
        $record.state='RolledBack'
        SaveJournal $recovery $record
        throw "Installation failed and was rolled back: $problem"
    } catch {
        if($_.Exception.Message -like 'Installation failed and was rolled back*'){throw}
        throw "Installation failed. Automatic rollback also failed. Keep $recovery and inspect manually. First error: $problem. Rollback error: $($_.Exception.Message)"
    }
}
} finally {
    if($lockHeld){$lockMutex.ReleaseMutex()}
    if($lockMutex){$lockMutex.Dispose()}
}
