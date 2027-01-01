# SPDX-License-Identifier: AGPL-3.0-only
# SoloStone Workshop 1.1.3. This file orchestrates local compilation and deployment.
[CmdletBinding()]
param(
    [ValidateSet('Check','Build','Install','Verify','Uninstall','Expand','Menu','Launch')][string]$Action='Check',
    [string]$SourceDirectory,
    [switch]$FetchSources,
    [string]$Python,
    [string]$Destination,
    [string]$Client,
    [string]$OriginalPlugin
)
$ErrorActionPreference='Stop'
if(!$IsWindows -or ![Environment]::Is64BitProcess -or $PSVersionTable.PSVersion.Major -lt 7){throw '请使用 64 位 Windows 和 PowerShell 7。'}
[Diagnostics.Process]::GetCurrentProcess().PriorityClass='BelowNormal'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$env:DOTNET_PROCESSOR_COUNT='2'
$privateRoot=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'SoloStone'
$workspace=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'SoloStoneWorkshop'
$built=Join-Path $workspace '1.1.3'
$official='64390D7ABA3DFDBD6EF84E2FA726C27DAE5BB20C8102080EFE9FA408763403F0'
$engine='117FD9204352B26F86E048463E18A49EA3C306355A0E3486BA9A0616337FD521'
$deploy=Join-Path $PSScriptRoot 'Deploy.ps1'
function FileHash([string]$file) {
    if(!(Test-Path -LiteralPath $file -PathType Leaf)){throw "缺少文件 $file"}
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $file).Hash
}
function FullPath([string]$p) {
    if([string]::IsNullOrWhiteSpace($p)){throw '需要完整路径。'}
    $p=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($p)
    return [IO.Path]::GetFullPath($p).TrimEnd('\','/')
}
function NoLinks([string]$path){
    $item=[IO.DirectoryInfo]::new($path)
    while($null -ne $item){
        if(Test-Path -LiteralPath $item.FullName){
            $found=Get-Item -LiteralPath $item.FullName -Force
            if($found.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "拒绝使用链接路径 $($item.FullName)"}
        }
        $item=$item.Parent
    }
}
function NewOutputPath([string]$path,[string[]]$deny){
    $path=FullPath $path
    if(![IO.Path]::IsPathFullyQualified($path) -or $path -notmatch '^[A-Za-z]:\\' -or (Test-Path -LiteralPath $path)){throw "请使用尚不存在的本地目录 $path"}
    NoLinks $path
    foreach($item in $deny){
        if(!$item){continue}
        $base=FullPath $item
        if($path -eq $base -or $path.StartsWith($base+'\',[StringComparison]::OrdinalIgnoreCase)){throw "禁止向该目录写入 $path"}
    }
    return $path
}
function CheckPackage {
    $list=Join-Path $PSScriptRoot 'SHA256SUMS'
    $seen=@{}
    foreach($line in [IO.File]::ReadAllLines($list)){
        if($line -notmatch '^([0-9a-fA-F]{64})  ([A-Za-z0-9_.-]+)$'){throw '文件校验清单格式错误。'}
        $digest=$Matches[1];$name=$Matches[2]
        $path=Join-Path $PSScriptRoot $name
        if($seen.ContainsKey($name) -or (FileHash $path) -ne $digest){throw "发布文件已变化或损坏 $name"}
        $seen[$name]=$true
    }
    foreach($name in 'Start.cmd','Workshop.ps1','Deploy.ps1','expand.py','Adventure.patch','Brawl.patch','BuildTools.patch',
        'Modifiers.patch','Desktop.patch','Notices.patch','Engine.patch','Plugin.patch','Pools.patch','CREDITS.md','LICENSE'){
        if(!$seen[$name]){throw "校验清单缺少 $name"}
    }
    return FileHash $list
}
function FindPython([string]$path) {
    $names=if($path){@($path)}else{@('py.exe','python.exe','python3.exe')}
    foreach($name in $names){
        $found=Get-Command -Name $name -CommandType Application -ErrorAction SilentlyContinue|Select-Object -First 1
        if(!$found -or $found.Source -match '\\WindowsApps\\python3?\.exe$'){continue}
        $exe=& $found.Source -I -B -X utf8 -c "import sys; assert sys.version_info >= (3,10); print(sys.executable)"
        if(!$LASTEXITCODE -and $exe -and (Test-Path -LiteralPath $exe -PathType Leaf)){return $exe}
    }
    throw '找不到 Python 3.10 或更高版本。请先安装 Python，或用 -Python 指定 python.exe。'
}
function ValidateEnvironment([string]$path) {
    if($PSVersionTable.PSVersion -lt [Version]'7.4.0'){throw '本机构建至少需要 64 位 PowerShell 7.4，建议使用 7.7。'}
    foreach($ref in 'Hearthstone_Data/Managed/Assembly-CSharp.dll','BepInEx/core/Mono.Cecil.dll',
        'BepInEx/unstripped_corlib/netstandard.dll','BepInEx/core/0Harmony.dll','Data/Win/dbf.unity3d',
        '.solostone-client'){
        if(!(Test-Path -LiteralPath (Join-Path $path $ref) -PathType Leaf)){throw "离线副本缺少 $ref"}
    }
    $assemblyHash=FileHash "$path/Hearthstone_Data/Managed/Assembly-CSharp.dll"
    $databaseHash=FileHash "$path/Data/Win/dbf.unity3d"
    if(!(($assemblyHash -eq '2408C5EAE3D5AB083B8B290A7278147159E79A3C6E72E1D922EF44028ED16AFB' -and $databaseHash -eq '1615239CFEE5332DD2F65A5DCBE17E6FA372BF53706F9836A662A7DBDE8EF51E') -or
         ($assemblyHash -eq '65E8B8E52C0CF9A62DA3C9E649DFD470DBB3B1D64BA9F2FE772245B7E9B60B88' -and $databaseHash -eq 'F453FF57A2E7F3F613378621E678EA2A5F8F23E2D2F61AC3E3F9C80DF1345B42'))){
        throw '当前客户端不属于工坊 1.1.3 核验过的 37.0.0 或 37.2.2.260747.258741 文件组合。请保留原安装。'
    }
    if((FileHash "$path/BepInEx/core/Mono.Cecil.dll") -ne '7AE470288FFF4A402899C254D0A76CEFEF55877F5C54F96E83C797CC5BB6E2F6'){throw 'SoloStone 编译依赖不匹配。'}
    if(!(Test-Path -LiteralPath "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe")){throw '请先安装 .NET Framework 4.8。'}
}
function CheckTools([string]$path) {
    NoLinks $path
    $m=Get-Content -LiteralPath "$path/build-manifest.json" -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
    if($m.schema -ne 1 -or $m.version -ne '1.1' -or $m.sourceKit -ne $script:releaseId){throw '本机构建与此源码包不一致，已停止。'}
    if(@($m.baseline['SoloStone.Plugin.dll']).Count -ne 1 -or $m.baseline['SoloStone.Plugin.dll'][0] -ne $script:official -or
       @($m.baseline['SabberStoneCore.dll']).Count -ne 1 -or $m.baseline['SabberStoneCore.dll'][0] -ne $script:engine){throw '基线校验信息不符。'}
    $files=@('plugins/SoloStone.Plugin.dll','plugins/SabberStoneCore.dll','plugins/DuelPanel.dll',
        'config/display.tsv','config/catalog27.tsv','config/treasures.tsv','config/ai27.tsv','config/ideas.tsv')
    if($m.files.Count -ne $files.Count){throw '构建清单缺少必要文件。'}
    foreach($rel in $files){
        $inputFile=Join-Path $path $rel
        NoLinks $inputFile
        if((FileHash $inputFile) -ne $m.files[$rel]){throw "本机构建文件有变动 $rel"}
    }
    foreach($tool in '工坊启动器 1.1/单机炉石工坊版.exe','对局修改器/单机炉石对局修改器.exe','修改器/单机炉石修改器.exe'){
        $exe=Join-Path $path $tool
        NoLinks $exe
        if((FileHash $exe) -ne $m.tools[$tool]){throw "本机程序有变动 $tool"}
    }
}
function RemoveBuildTemp([string]$folder,[string]$parent,[string]$leaf){
    $checked=(Resolve-Path -LiteralPath $folder).Path
    if($leaf -notmatch '^ss11-[a-f0-9]{32}$' -or $checked -ne [IO.Path]::Combine($parent,$leaf) -or
       (Split-Path -Parent $checked) -ne $parent){throw '无法安全清理临时目录。'}
    NoLinks $checked
    $linked=Get-ChildItem -LiteralPath $checked -Force -Recurse -Attributes ReparsePoint | Select-Object -First 1
    if($linked){throw '临时目录中出现链接，已保留现场。'}
    Remove-Item -LiteralPath $checked -Force -Recurse
}
$releaseId=CheckPackage
Write-Host 'PASS 1.1.3 源码包文件校验'
if($Action -notin 'Build','Expand' -and ($Client -or $OriginalPlugin -or $Destination)){
    throw '自定义客户端、原插件和输出路径仅供独立构建使用。'
}
if($Action -eq 'Menu'){
    Write-Host '单机炉石工坊版 1.1  /  离线单人工具'
    Write-Host '请先阅读 README.md。仅适配指定的 SoloStone 0.8.1 环境。'
    Write-Host '1  检查环境（只读）'
    Write-Host '2  构建并安装（首次从 GitHub 下载两个开源源码包，不含游戏本体）'
    Write-Host '3  验证已安装的工坊文件'
    Write-Host '4  回退到安装前的插件和配置'
    Write-Host '5  校验并启动工坊'
    Write-Host 'Q  退出'
    switch(Read-Host '请选择'){
        '1' {$Action='Check'}
        '2' {$Action='Install'; $FetchSources=$true}
        '3' {$Action='Verify'}
        '4' {if((Read-Host '回退后独立工具和本机备份仍会保留。确认回退请输入 Y') -ne 'Y'){return};$Action='Uninstall'}
        '5' {$Action='Launch'}
        default {return}
    }
}
if($Action -eq 'Uninstall'){
    & $deploy -Action Uninstall -Root $privateRoot
    Write-Host '已还原游戏插件与配置。独立工具和个人备份保留在本机。'
    return
}
if($Action -in 'Verify','Launch'){
    CheckTools $built
    & $deploy -Action Verify -Root $privateRoot -Build $built
    if($Action -eq 'Launch'){
        $launcher=Join-Path $built '工坊启动器 1.1\单机炉石工坊版.exe'
        Start-Process -FilePath $launcher -WorkingDirectory (Split-Path $launcher -Parent)
    }
    return
}
if($Action -eq 'Expand'){
    $pythonExe=FindPython $Python
    $out=NewOutputPath $Destination @($privateRoot,$workspace,$PSScriptRoot)
    & $pythonExe -I -B -X utf8 "$PSScriptRoot/expand.py" $out
    if($LASTEXITCODE){throw '源码展开失败。'}
    Write-Host "仅展开工坊源码 $out"
    return
}
if($Action -ne 'Build' -or !$Client){
    & $deploy -Action Check -Root $privateRoot
    $appFolder=if(Test-Path -LiteralPath "$privateRoot/app"){'app'}else{'workshop-launcher-081'}
    if(!(Test-Path -LiteralPath "$privateRoot/$appFolder/SoloStone.exe" -PathType Leaf)){throw '未找到 SoloStone 启动器。请运行一键启动完成准备。'}
    $record=Get-Content -LiteralPath "$privateRoot/install.json" -Raw -Encoding utf8|ConvertFrom-Json -AsHashtable
    $Client=FullPath $record.clientPath
    if($Action -eq 'Install' -and (Test-Path -LiteralPath $built)){
        NoLinks $Client
        ValidateEnvironment $Client
        CheckTools $built
        & $deploy -Action Install -Build $built -Root $privateRoot
        & $deploy -Action Verify -Build $built -Root $privateRoot
        Write-Host "工坊启动器 $built\工坊启动器 1.1\单机炉石工坊版.exe"
        return
    }
}
$Client=FullPath $Client
NoLinks $Client
ValidateEnvironment $Client
if(!$OriginalPlugin){$OriginalPlugin=Join-Path $Client 'BepInEx/plugins/SoloStone.Plugin.dll'}
$OriginalPlugin=FullPath $OriginalPlugin
if((FileHash $OriginalPlugin) -ne $official -or
   ($Action -ne 'Build' -and (FileHash "$Client/BepInEx/plugins/SabberStoneCore.dll") -ne $engine)){
    if($Action -eq 'Check' -and (Test-Path -LiteralPath "$built/build-manifest.json")){
        CheckTools $built
        & $deploy -Action Verify -Build $built -Root $privateRoot
        return
    }
    throw '此安装已修改，或并非指定的原版 SoloStone 0.8.1。工坊不会覆盖其他补丁。'
}
if($Action -eq 'Install' -and (Test-Path -LiteralPath "$Client/BepInEx/plugins/DuelPanel.dll")){throw '已有未登记的对局插件，已停止。'}
$pythonExe=FindPython $Python
if($Action -eq 'Check'){Write-Host 'PASS 版本、身份、AppContainer 标记和本机构建依赖';return}
if($Action -eq 'Build'){
    if(!$Destination){throw '请用 -Destination 指定本机构建的新目录。'}
    $built=NewOutputPath $Destination @($PSScriptRoot,$Client,$privateRoot,$workspace,$record.source)
}else{
    $built=NewOutputPath $built @($PSScriptRoot,$Client,$privateRoot,$record.source)
}
if($SourceDirectory -and $FetchSources){throw '请选择联网获取开源源码或提供本机源码目录。'}
if(!$SourceDirectory -and !$FetchSources){throw '请使用 -FetchSources，或用 -SourceDirectory 指定两个源码 ZIP 所在的目录。'}
$parent=FullPath ([IO.Path]::GetTempPath())
NoLinks $parent
$leaf='ss11-'+[Guid]::NewGuid().ToString('N')
$temp=NewOutputPath ([IO.Path]::Combine($parent,$leaf)) @($Client,$privateRoot,$workspace,$PSScriptRoot,$record.source)
[void][IO.Directory]::CreateDirectory($temp)
try{
    $kit=Join-Path $temp 'kit'
    $localBuild=Join-Path $temp 'output'
    & $pythonExe -I -B -X utf8 "$PSScriptRoot/expand.py" $kit
    if($LASTEXITCODE){throw '工坊补丁展开失败。'}
    if($FetchSources){
        Write-Host '仅获取两个固定提交的开源项目 ZIP，构建器将按文件校验实际读取的内容。'
        $SourceDirectory=Join-Path $temp 'inputs'
        [void][IO.Directory]::CreateDirectory($SourceDirectory)
        $urls=@{
            'SoloStone.zip'='https://codeload.github.com/KeyStarr/SoloStone/zip/0ffe314546a780b715fdbe7841fa9ce1da7858e3'
            'Chinese.zip'='https://codeload.github.com/MyMasterYi/SoloStone-zh-CN/zip/818a144a2b7df95c709c7d60f488d1bc408163f3'
        }
        foreach($name in $urls.Keys){
            Invoke-WebRequest -Uri $urls[$name] -OutFile (Join-Path $SourceDirectory $name) -TimeoutSec 180
        }
    }
    $SourceDirectory=FullPath $SourceDirectory
    foreach($name in 'SoloStone.zip','Chinese.zip'){
        if(!(Test-Path -LiteralPath (Join-Path $SourceDirectory $name) -PathType Leaf)){throw "缺少 $name"}
    }
    & "$PSHOME/pwsh.exe" -NoProfile -NoLogo -NonInteractive -File "$kit/tools/Build.ps1" -Client $Client -Stock $OriginalPlugin -SourceDirectory $SourceDirectory -Python $pythonExe -TempRoot $temp -Build $localBuild -ReleaseId $releaseId
    if($LASTEXITCODE){throw '工坊构建失败。未进入安装步骤。'}
    CheckTools $localBuild
    $folder=Split-Path -Parent $built
    NoLinks $folder
    [void][IO.Directory]::CreateDirectory($folder)
    if(Test-Path -LiteralPath $built){throw '目标目录在构建期间已出现，请检查。'}
    $copyName='ss11-'+[Guid]::NewGuid().ToString('N')
    $pending=NewOutputPath ([IO.Path]::Combine($folder,$copyName)) @($Client,$privateRoot,$PSScriptRoot,$record.source)
    try{
        Copy-Item -LiteralPath $localBuild -Destination $pending -Recurse
        CheckTools $pending
        if((Resolve-Path -LiteralPath $pending).Path -ne $pending -or
           (Split-Path -Parent $pending) -ne $folder -or (Split-Path -Parent $built) -ne $folder -or
           (Test-Path -LiteralPath $built)){throw '输出目录已变化，已停止写入。'}
        NoLinks $built
        [IO.Directory]::Move($pending,$built)
    }finally{
        if(Test-Path -LiteralPath $pending){RemoveBuildTemp $pending $folder $copyName}
    }
    CheckTools $built
}finally{
    RemoveBuildTemp $temp $parent $leaf
}
if($Action -eq 'Install'){
    & $deploy -Action Install -Root $privateRoot -Build $built
    & $deploy -Action Verify -Root $privateRoot -Build $built
    Write-Host "工坊启动器 $built\工坊启动器 1.1\单机炉石工坊版.exe"
}else{
    Write-Host "本机构建目录 $built"
    Write-Host '尚未安装，未改动游戏或存档。'
}
