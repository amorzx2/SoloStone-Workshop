// SPDX-License-Identifier: AGPL-3.0-only
// Only this front end runs in Windows PowerShell. Player data stays on this PC.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Microsoft.Win32;

namespace SoloStoneWorkshop
{
    internal enum Route { Fresh, Protect, Install, Resume, Play, Portable }
    internal sealed class PlayerInstall
    {
        internal readonly string Home, Tools, Build;
        internal readonly string Kit;
        const string Bundle = "workshop-launcher-081";
        const string BundleId = ".workshop-install-id";
        const string ZipName = "SoloStone-0.8.1.zip";
        const string ZipUrl = "https://github.com/KeyStarr/SoloStone/releases/download/v0.8.1/SoloStone-0.8.1.zip";
        const string ZipHash = "b5194e7d21dbaf6d3163bbe4df8ddb225a558684b938488c5b72aba35807aa19";
        const string FullBundleHash = "ce6cb73b34f7e760488d15e88566c9c9bd10df6ffe2b47ab9b55f5b6212bfb30";
        const string RuntimeHash = "80668e6af0abcde03a79a26dfc5018e8134e47ee1cd4cae7b51f01c05ff77616";
        internal bool Unpacked { get { return File.Exists(Path.Combine(Home,"install.json")) && !Directory.Exists(Path.Combine(Home,"app")); } }
        internal string LauncherDir { get { return Path.Combine(Home, Unpacked ? Bundle : "app"); } }
        internal string App { get { return Path.Combine(LauncherDir, "SoloStone.exe"); } }
        internal string InstalledHome { get { return Path.Combine(Build, "工坊启动器 1.1", "单机炉石工坊版.exe"); } }
        internal string Panel { get { return Path.Combine(Build, "对局修改器", "单机炉石对局修改器.exe"); } }
        internal string SavesTool { get { return Path.Combine(Build, "修改器", "单机炉石修改器.exe"); } }
        internal string Journal { get { return Path.Combine(Home, "workshop-1.1-recovery", "journal.json"); } }
        internal const string Package = "fa46ff15f2ce8bbfa9f117fa918a004cfaf4d4219e28f4fd36fd5ae34eb1cbbf";
        
        internal const string AssemblyDigest = "2408c5eae3d5ab083b8b290a7278147159e79a3c6e72e1d922ef44028ed16afb";
        internal const string AssemblyDigest3722 = "65e8b8e52c0cf9a62da3c9e649dfd470dbb3b1d64ba9f2fe772245b7e9b60b88";
        internal const string DatabaseDigest = "1615239cfee5332dd2f65a5dcbe17e6fa372bf53706f9836a662a7dbde8ef51e";
        internal const string DatabaseDigest3722 = "f453ff57a2e7f3f613378621e678ea2a5f8f23e2d2f61ac3e3f9c80df1345b42";
        internal const string UpstreamSetup = "SoloStone-Setup-0.8.1.exe";
        internal const string SetupHash = "1adb6c3291cc61e2ec5e38379cb20bef0d03cb397b44f03ec8a38a7d34d70d9b";
        internal const string SetupUrl = "https://github.com/KeyStarr/SoloStone/releases/download/v0.8.1/" + UpstreamSetup;
        internal const string PowerShellZip = "PowerShell-7.6.6-win-x64.zip";
        internal const string PowerShellUrl = "https://github.com/PowerShell/PowerShell/releases/download/v7.6.6/" + PowerShellZip;
        internal const string PowerShellHash = "02fe458be20493fbdf43f61ea20610b811ee6c738ab1676c61b9cfcd1a33c860";
        internal const string PowerShellTree = "1aefd2511c2cf1d5b0cab1c2e8b6e1f299cf18bbabf1ec0989c4a428268a4319";
        internal const string PythonZip = "python-3.14.11-embed-amd64.zip";
        internal const string PythonUrl = "https://www.python.org/ftp/python/3.14.11/" + PythonZip;
        internal const string PythonHash = "52b9775fe08eb7344068fb2ea161482cd78fdccbbe921603271cd60aaaec5964";
        internal const string PythonTree = "6102ae28fbda0373eff7de74f1cc412df020c89a7108451db8fa837487a1c354";
        internal const string OriginalPlugin = "64390d7aba3dfdbd6ef84e2fa726c27dae5bb20c8102080efe9fa408763403f0";
        internal const string OriginalEngine = "117fd9204352b26f86e048463e18a49ea3c306355a0e3486ba9a0616337fd521";
        internal Action<string,string,int> Report = delegate {};
        internal Action<string> Trace = delegate {};
        internal PlayerInstall(string kit, string local) {
            Kit = Path.GetFullPath(kit);
            Home = Path.Combine(local, "SoloStone");
            Tools = Path.Combine(local, "SoloStoneWorkshop", "runtime11");
            Build = Path.Combine(local, "SoloStoneWorkshop", "1.1.3");
        }
        internal static string Hex(byte[] d) { return BitConverter.ToString(d).Replace("-", "").ToLowerInvariant(); }
        internal static string Digest(string path) {
            using (var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
            using (var sha = SHA256.Create()) return Hex(sha.ComputeHash(stream));
        }
        internal static void Need(bool condition, string message) {
            if (!condition) throw new InvalidOperationException(message);
        }
        internal static void Plain(string path) {
            for (var item = new DirectoryInfo(Path.GetFullPath(path)); item != null; item = item.Parent) {
                if (Directory.Exists(item.FullName) || File.Exists(item.FullName))
                    Need((File.GetAttributes(item.FullName) & FileAttributes.ReparsePoint)==0, "请使用本机普通文件夹。不能使用链接或重定向目录。");
            }
        }
        internal static string ReadField(string file,string key) {
            Plain(file);
            Need(File.Exists(file) && new FileInfo(file).Length < 16000000, "缺少安装记录或记录异常，请先在原启动器里检查安装。");
            var data = new JavaScriptSerializer { MaxJsonLength = 16000000 }.Deserialize<Dictionary<string,object>>(File.ReadAllText(file));
            object val;
            Need(data != null && data.ContainsKey(key), "安装记录不完整，请先检查原有安装。");
            data.TryGetValue(key, out val);
            return Convert.ToString(val);
        }
        internal void CheckKit() {
            Need(Environment.Is64BitProcess && Environment.Is64BitOperatingSystem, "请使用 64 位 Windows 10 或 11。");
            Plain(Kit);
            var sums = Path.Combine(Kit,"SHA256SUMS");
            Plain(sums);
            Need(File.Exists(sums) && Digest(sums) == Package, "文件缺失或版本混用。请把下载的压缩包完整解压到一个新文件夹。");
            foreach (string line in File.ReadAllLines(sums)) {
                Need(Regex.IsMatch(line, @"^[0-9a-f]{64}  [A-Za-z0-9_.-]+$"), "文件校验清单异常。");
                string file = Path.Combine(Kit, line.Substring(66));
                Plain(file);
                Need(File.Exists(file) && Digest(file)==line.Substring(0,64), "请重新完整解压。缺失或已变化的文件为 " + Path.GetFileName(file));
            }
        }
        internal static void CheckHearthstone(string client) {
            const string mismatch = "客户端与工坊 1.1.3 不匹配。仅核验过指定的 37.0.0 和 37.2.2.260747.258741。请保留现有游戏。";
            Need(!String.IsNullOrWhiteSpace(client) && Path.IsPathRooted(client), "请选择本机炉石传说的安装目录。");
            Plain(client);
            string asm=Path.Combine(client, "Hearthstone_Data", "Managed", "Assembly-CSharp.dll");
            string data=Path.Combine(client,"Data","Win","dbf.unity3d");
            foreach(string file in new[]{Path.Combine(client,"Hearthstone.exe"),asm,data}) {
                Plain(file); Need(File.Exists(file), "找不到 " + Path.GetFileName(file) + "，请确认选的是完整的炉石传说安装目录。");
            }
            string assemblyHash = Digest(asm), databaseHash = Digest(data);
            Need((assemblyHash==AssemblyDigest && databaseHash==DatabaseDigest)
                || (assemblyHash==AssemblyDigest3722 && databaseHash==DatabaseDigest3722), mismatch);
        }
        internal static IEnumerable<string> Candidates() {
            var found = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach(var hive in new[]{RegistryHive.CurrentUser,RegistryHive.LocalMachine})
            foreach(var view in new[]{RegistryView.Registry32,RegistryView.Registry64}) {
                try {
                    using(var key = RegistryKey.OpenBaseKey(hive,view)) {
                        foreach(var part in new[]{@"SOFTWARE\Blizzard Entertainment\Hearthstone", @"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Hearthstone"}) {
                            using(var sub = key.OpenSubKey(part)){
                                if(sub==null) continue;
                                foreach(var n in new[]{"InstallLocation","InstallPath"}) {
                                    var v=(sub.GetValue(n) as string ?? "").Trim().Trim('"');
                                    if(Path.IsPathRooted(v) && !v.StartsWith(@"\\") && File.Exists(Path.Combine(v,"Hearthstone.exe"))) found.Add(v);
                                }
                            }
                        }
                    }
                } catch (Exception) { /* manual selection remains available */ }
            }
            foreach (var d in DriveInfo.GetDrives()) {
                try {
                    if (d.DriveType!=DriveType.Fixed) continue;
                    foreach (var sub in new[]{"Hearthstone", @"Program Files (x86)\Hearthstone", @"Program Files\Hearthstone", @"Games\Hearthstone"}) {
                        var path=Path.Combine(d.RootDirectory.FullName,sub);
                        if (File.Exists(Path.Combine(path,"Hearthstone.exe"))) found.Add(path);
                    }
                } catch (IOException) {}
            }
            return found;
        }
        internal Route Inspect(bool full) {
            Plain(Home); Plain(Build); Plain(Tools);
            var record = Path.Combine(Home, "install.json");
            var manifest = Path.Combine(Build,"build-manifest.json");
            if (!File.Exists(record)) {
                Need(!File.Exists(Journal) && !Directory.Exists(Build) && !File.Exists(manifest) && !Directory.Exists(Path.Combine(Home,"client")) && !Directory.Exists(Path.Combine(Home,Bundle)), "检测到未完成或已有的离线安装。请先用原 SoloStone 启动器检查，勿重复安装。");
                return Route.Fresh;
            }
            Need(ReadField(record,"releaseVersion")=="0.8.1", "安装记录的版本不是 SoloStone 0.8.1，请先核对原启动器版本。");
            Need(String.Equals(Path.GetFullPath(ReadField(record,"root")).TrimEnd('\\'),Path.GetFullPath(Home).TrimEnd('\\'),StringComparison.OrdinalIgnoreCase),
                 "SoloStone 记录指向另一个安装目录，已保留现有文件。");
            foreach(var pending in new[]{"install.pending.json",@"state\client-backup.pending.json",@"updates\journal.json"})
                Need(!File.Exists(Path.Combine(Home,pending)), "上次安装或更新尚未完成，请先打开原 SoloStone 完成处理。");
            Plain(App); Plain(Path.Combine(Home,"app"));
            bool zip=Unpacked;
            bool prepare=zip && !Directory.Exists(LauncherDir);
            Need(!File.Exists(Path.Combine(Home,"app")) && !File.Exists(LauncherDir),"启动器目录被同名文件占用，已停止。");
            Need(prepare || File.Exists(App),zip?"工坊专用启动器不完整，请保留目录和存档。":"安装版的 app 文件夹里缺少 SoloStone.exe，请先检查原安装。");
            var client=ReadField(record,"clientPath");
            var source=ReadField(record,"source");
            string id=ReadField(record,"installId");
            Need(Regex.IsMatch(id,"^[a-f0-9]{32}$") && Path.IsPathRooted(client) && Path.IsPathRooted(source)
                && !client.StartsWith(@"\\") && !source.StartsWith(@"\\")
                && !String.Equals(Path.GetFullPath(client).TrimEnd('\\'),Path.GetFullPath(source).TrimEnd('\\'),StringComparison.OrdinalIgnoreCase),
                "没有确认独立离线副本。请先在 SoloStone 里检查安装。");
            var flags=new List<string>{Path.Combine(client,".solostone-client")};
            if(!prepare)flags.Add(Path.Combine(LauncherDir,zip?BundleId:".solostone-app"));
            foreach(var flag in flags) {
                Plain(flag); Need(File.Exists(flag) && File.ReadAllText(flag).Trim()==id, "离线副本与启动器记录不一致。请先检查原安装。");
            }
            var protection = Path.Combine(Home,"state","appcontainer.id");
            Plain(protection);
            bool needsProtection=!File.Exists(protection);
            Need(needsProtection || (new FileInfo(protection).Length==32 && File.ReadAllText(protection)==id), "AppContainer 记录异常。请在 SoloStone 里重新检查隔离设置。");
            string recovery=File.Exists(Journal)?ReadField(Journal,"state"):"";
            Need(recovery=="" || recovery=="Installed" || recovery=="Uninstalled" || recovery=="RolledBack", "上次操作尚未结束。请保留恢复目录，先核查原安装。");
            if(full) CheckHearthstone(client);
            if(prepare) {
                Need(recovery=="" && !Directory.Exists(Path.GetDirectoryName(Journal)),
                     "发现旧工坊的回退记录，无法判断原启动器位置。请保留原文件，勿覆盖。");
                Need(ReadField(record,"schema")=="2","此解压版的安装记录格式暂不受支持。");
                var payload=new JavaScriptSerializer().Deserialize<Dictionary<string,object>>(File.ReadAllText(record))["payload"] as Dictionary<string,object>;
                Need(payload!=null && Convert.ToString(payload["sourceRevision"])=="0ffe314546a780b715fdbe7841fa9ce1da7858e3" &&
                     String.Equals(Convert.ToString(payload["pluginSha256"]), OriginalPlugin, StringComparison.OrdinalIgnoreCase) &&
                     String.Equals(Convert.ToString(payload["engineSha256"]), OriginalEngine, StringComparison.OrdinalIgnoreCase),
                     "这份解压版的组件与原版 0.8.1 不一致，已有修改会保留。");
            }
            if(!prepare && needsProtection)return Route.Protect;
            if(recovery=="Installed" && !File.Exists(manifest))
                throw new InvalidOperationException("发现已安装的旧版工坊。请用旧版入口回退补丁，然后安装 1.1.3。原存档保留。");
            if(File.Exists(manifest)){
                string key=ReadField(manifest,"sourceKit").ToLowerInvariant();
                Need(key==Package, "本机已有另一版工坊。请用原版入口回退后再安装 1.1.3。");
                if(recovery=="Installed") return Route.Play;
            }
            var plugins=Path.Combine(client,"BepInEx","plugins");
            var a=Path.Combine(plugins,"SoloStone.Plugin.dll");
            var b=Path.Combine(plugins,"SabberStoneCore.dll");
            Plain(a); Plain(b);
            Need(recovery!="Installed" && File.Exists(a) && File.Exists(b)
                 && !File.Exists(Path.Combine(plugins,"DuelPanel.dll")) && Digest(a)==OriginalPlugin && Digest(b)==OriginalEngine,
                 "发现已经改过的离线版本，未覆盖。原来就有工坊的玩家请从原入口启动，无需重装。");
            if(prepare) {
                Need(!File.Exists(Path.Combine(plugins,"DuelPanel.dll")),"离线副本中已有其他对局插件，未覆盖。");
                return Route.Portable;
            }
            if(File.Exists(manifest))return Route.Resume;
            Need(!Directory.Exists(Build), "工坊构建目录已存在但缺少记录。请先保留现场并核查。");
            return Route.Install;
        }
        internal static string TreeHash(string path,bool runtimeOnly=false) {
            Plain(path);
            string root=Path.GetFullPath(path).TrimEnd('\\')+"\\";
            var names=new SortedDictionary<string,string>(StringComparer.Ordinal);
            var todo=new Stack<string>();
            todo.Push(root);
            while(todo.Count!=0) {
                string here=todo.Pop();
                foreach(string dir in Directory.GetDirectories(here)) { Plain(dir); todo.Push(dir); }
                foreach(string f in Directory.GetFiles(here)) {
                    if((File.GetAttributes(f)&FileAttributes.ReparsePoint)!=0)
                        throw new IOException("工具目录出现链接，已停止。");
                    names.Add(f.Substring(root.Length).Replace('\\','/'),f);
                }
                Need(names.Count<=3000 && todo.Count<=3000, "工具目录异常，请检查便携工具。");
            }
            using(var buffer=new MemoryStream())
            using(var sha=SHA256.Create()) {
                foreach(var item in names) {
                    // Deployment verifies the three mutable payload files against the install and recovery records.
                    if(runtimeOnly && (item.Key==BundleId || item.Key=="payload.json" ||
                       item.Key=="payload/BepInEx/plugins/SoloStone.Plugin.dll" ||
                       item.Key=="payload/BepInEx/plugins/SabberStoneCore.dll"))continue;
                    byte[] name=Encoding.UTF8.GetBytes(item.Key);
                    buffer.Write(name,0,name.Length); buffer.WriteByte(0);
                    using(var file=File.OpenRead(item.Value)) {
                        var digest=sha.ComputeHash(file);
                        buffer.Write(digest,0,digest.Length);
                    }
                }
                return Hex(sha.ComputeHash(buffer.ToArray()));
            }
        }
        internal string GetFile(string name,string url,string hash,string label) {
            Plain(Tools);
            Directory.CreateDirectory(Tools);
            string output=Path.Combine(Tools,name);
            string offline=Path.Combine(Kit,"Offline",name);
            Plain(output); Plain(offline);
            Report("准备 "+label,"核对下载文件…", -1);
            if(File.Exists(output)) {
                Need(Digest(output)==hash,"下载文件损坏，已停止。请检查文件后重试。\n"+output);
                return output;
            }
            string pending=Path.Combine(Tools,Guid.NewGuid().ToString("N")+".part");
            try {
                if(File.Exists(offline)) File.Copy(offline,pending,false);
                else {
                    ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
                    var request=(HttpWebRequest)WebRequest.Create(url);
                    request.Timeout=60000; request.ReadWriteTimeout=60000; request.MaximumAutomaticRedirections=8;
                    request.UserAgent="SoloStone-Workshop/1.1 (Windows)";
                    try {
                        using(var response=(HttpWebResponse)request.GetResponse())
                        using(var stream=response.GetResponseStream())
                        using(var dest=new FileStream(pending,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
                            Need(response.ResponseUri.Scheme=="https" && response.StatusCode==HttpStatusCode.OK, "下载地址异常，已停止。");
                            var timer=Stopwatch.StartNew();
                            byte[] data=new byte[131072];
                            int size;
                            long n=0, total=response.ContentLength;
                            while((size=stream.Read(data,0,data.Length))>0) {
                                n+=size;
                                Need(n<180000000,"下载超过预期大小，已中止。");
                                dest.Write(data,0,size);
                                if(timer.ElapsedMilliseconds>140 || n==total) {
                                    timer.Restart();
                                    string msg=(n/1048576.0).ToString("0.0")+(total>0?" / "+(total/1048576.0).ToString("0.0"):"")+" MB";
                                    Report("正在下载 "+label,msg+"    "+new Uri(url).Host,total>0?(int)(n*100/total):-1);
                                }
                            }
                        }
                    } catch(WebException ex) {
                        throw new IOException("下载 "+name+" 失败。请检查网络后重试，已完成的文件可继续使用。\n也可以按 README 的说明手动准备文件。",ex);
                    }
                }
                Need(Digest(pending)==hash, name+" 校验失败，未运行。请核实文件来源后重试。");
                File.Move(pending,output);
                return output;
            } finally {
                if(File.Exists(pending)) { Plain(pending); File.Delete(pending); }
            }
        }
        internal string Tool(bool ps,bool mayFetch) {
            string dir=Path.Combine(Tools,ps?"ps766":"py314");
            string tree=ps?PowerShellTree:PythonTree;
            string label=ps?"PowerShell 7":"Python 3";
            string exe=Path.Combine(dir,ps?"pwsh.exe":"python.exe");
            Plain(dir);
            if(!Directory.Exists(dir)) {
                Need(mayFetch, "缺少便携工具。请重新打开工坊菜单，按提示准备工具。");
                string zip=ps?GetFile(PowerShellZip,PowerShellUrl,PowerShellHash,label)
                             :GetFile(PythonZip,PythonUrl,PythonHash,label);
                Report("展开 "+label,"便携工具只保存在当前用户的本机目录。",-1);
                string part=Path.Combine(Tools,"preparing-"+Guid.NewGuid().ToString("N"));
                Need(!Directory.Exists(part) && !File.Exists(part),"临时目录冲突，请重试。");
                ZipFile.ExtractToDirectory(zip,part);
                Plain(part); Plain(dir);
                Need(TreeHash(part)==tree && !Directory.Exists(dir) && Path.GetDirectoryName(Path.GetFullPath(part))==Path.GetFullPath(Tools),
                     label+" 解压校验失败，已停止。");
                Directory.Move(part,dir);
            } else {
                Report("检查 "+label,"核对本机便携工具…",-1);
                Need(TreeHash(dir)==tree, label+" 文件与校验记录不符，未启动。请关闭工具，检查该目录后重试。\n"+dir);
            }
            Plain(exe);
            Need(File.Exists(exe), "便携工具不完整。");
            return exe;
        }
        internal bool HasPowerShell { get { return File.Exists(Path.Combine(Tools,"ps766","pwsh.exe")); } }
        internal void PreparePortable() {
            CheckKit();
            RequireClosed(false);
            Need(Inspect(true)==Route.Portable,"本机状态已变化，请重新检查。");
            string record=Path.Combine(Home,"install.json");
            string id=ReadField(record,"installId"), before=Digest(record);
            string archive=GetFile(ZipName,ZipUrl,ZipHash,"SoloStone 解压版启动器");
            string destination=Path.Combine(Home,Bundle);
            string stage=Path.Combine(Home,Bundle+"-preparing-"+Guid.NewGuid().ToString("N"));
            Plain(destination); Plain(stage);
            Need(!Directory.Exists(stage) && !File.Exists(stage),"准备目录发生冲突，请重试。");
            Report("准备解压版启动器","沿用原单机副本，保留原启动器和存档。",-1);
            bool staged=false;
            try {
                using(var locked=File.Open(archive,FileMode.Open,FileAccess.Read,FileShare.Read))
                using(var sha=SHA256.Create()) {
                    Need(Hex(sha.ComputeHash(locked))==ZipHash,"启动器压缩包校验失败，未运行。");
                    Directory.CreateDirectory(stage); staged=true;
                    ZipFile.ExtractToDirectory(archive,stage);
                }
                Need(TreeHash(stage)==FullBundleHash,"启动器解压校验失败。请重试或检查安全软件的拦截记录。");
                File.WriteAllText(Path.Combine(stage,BundleId),id,new UTF8Encoding(false));
                RequireClosed(false);
                Need(Digest(record)==before && Inspect(true)==Route.Portable && !Directory.Exists(destination),
                     "准备期间离线安装有变动，未覆盖原目录。请重新检查。");
                Directory.Move(stage,destination); staged=false;
            } finally {
                if(staged && Directory.Exists(stage)) {
                    Plain(stage);
                    if(Path.GetDirectoryName(Path.GetFullPath(stage))==Path.GetFullPath(Home) &&
                       Path.GetFileName(stage).StartsWith(Bundle+"-preparing-",StringComparison.Ordinal)) {
                        TreeHash(stage);
                        Directory.Delete(stage,true);
                    }
                }
            }
            CheckApp();
        }
        internal void CheckApp() {
            string release=Path.Combine(LauncherDir,"release.json");
            Plain(App);
            if(Unpacked) {
                var marker=Path.Combine(LauncherDir,BundleId);
                Plain(marker);
                Need(File.Exists(marker) && File.ReadAllText(marker).Trim()==ReadField(Path.Combine(Home,"install.json"),"installId")
                     && TreeHash(LauncherDir,true)==RuntimeHash,
                     "工坊专用启动器的文件或安装标识有变化，已停止。原解压版和存档保留。");
            }
            Need(File.Exists(App) && ReadField(release,"version")=="0.8.1"
              && ReadField(release,"sourceRevision")=="0ffe314546a780b715fdbe7841fa9ce1da7858e3",
              "请先在原 SoloStone 0.8.1 里检查安装。工坊将保留已有文件。");
        }
        internal static void RequireClosed(bool fresh) {
            string[] names=fresh?new[]{"Hearthstone","SoloStone","Battle.net","Battle.net Launcher"}:new[]{"Hearthstone","SoloStone"};
            foreach(string name in names) {
                var running=Process.GetProcessesByName(name);
                foreach(var p in running)p.Dispose();
                Need(running.Length==0, "请先正常退出 "+name+"，再点重试。工坊不会替你结束进程。");
            }
        }
        internal static string Quote(string name) {
            Need(!name.Contains("\"") && !name.EndsWith("\\"),"路径无效，请将文件放到独立的本地文件夹。");
            return "\""+name+"\"";
        }
        internal static void OpenProgram(string path,string args,bool wait) {
            Plain(path);
            var start=new ProcessStartInfo(path,args){WorkingDirectory=Path.GetDirectoryName(path), UseShellExecute=false};
            using(var app=Process.Start(start)) {
                Need(app!=null,"无法启动程序。请检查本机设置。");
                if(wait) {
                    app.WaitForExit();
                    Need(app.ExitCode==0,"SoloStone 向导没有完成。请保留原目录，按上游提示检查后重试。");
                }
            }
        }
        internal void Execute(string program,string arguments,bool game) {
            Plain(program);
            var info=new ProcessStartInfo(program,arguments){
                WorkingDirectory=game?Path.GetDirectoryName(App):Kit,
                UseShellExecute=false, CreateNoWindow=true, RedirectStandardOutput=true, RedirectStandardError=true,
                StandardOutputEncoding=Encoding.UTF8,StandardErrorEncoding=Encoding.UTF8
            };
            if(!game) {
                info.EnvironmentVariables["POWERSHELL_TELEMETRY_OPTOUT"]="1";
                info.EnvironmentVariables["POWERSHELL_UPDATECHECK"]="Off";
                info.EnvironmentVariables["DOTNET_CLI_TELEMETRY_OPTOUT"]="1";
                info.EnvironmentVariables["DOTNET_PROCESSOR_COUNT"]="2";
                info.EnvironmentVariables["NO_COLOR"]="1";
            }
            using(var proc=new Process{StartInfo=info}) {
                var last=new Queue<string>();
                DataReceivedEventHandler onText=delegate(object sender,DataReceivedEventArgs e){
                    if(String.IsNullOrWhiteSpace(e.Data))return;
                    string line=Regex.Replace(e.Data.Trim(),@"\x1B\[[0-9;]*m","");
                    lock(last) {
                        Trace(line);
                        if(last.Count==30)last.Dequeue();
                        last.Enqueue(line);
                        var step=Regex.Match(line,@"^\[([1-6])/6\]\s*(.*)$");
                        if(!game && step.Success)
                            Report("准备工坊    "+step.Groups[1].Value+" / 6",step.Groups[2].Value,Int32.Parse(step.Groups[1].Value)*15);
                    }
                };
                proc.OutputDataReceived+=onText;
                proc.ErrorDataReceived+=onText;
                Need(proc.Start(),"程序启动失败，请检查系统策略。");
                proc.BeginOutputReadLine(); proc.BeginErrorReadLine();
                proc.WaitForExit();
                if(proc.ExitCode!=0) {
                    string reason=String.Join("\n",last.Where(x=>!x.StartsWith("PASS ")).ToArray());
                    if(reason.Length>550)reason=reason.Substring(reason.Length-550);
                    throw new InvalidOperationException((game?"SoloStone 未能正常启动或退出。请先检查原启动器的离线设置。":
                        "工坊操作未完成。请保留回退目录，检查网络、文件和脚本执行策略。")+"\n"+reason);
                }
            }
        }
        internal void RunPatch(string action,bool fetch, bool compile) {
            CheckKit();
            var ps=Tool(true,fetch);
            string args="-NoLogo -NoProfile -NonInteractive -File "+Quote(Path.Combine(Kit,"Workshop.ps1"))+" -Action "+action;
            if(compile) {
                var python=Tool(false,fetch);
                string offline=Path.Combine(Kit,"Offline");
                Plain(offline);
                string first=Path.Combine(offline,"SoloStone.zip"), second=Path.Combine(offline,"Chinese.zip");
                Plain(first); Plain(second);
                bool local=File.Exists(first) || File.Exists(second);
                Need(!local || (File.Exists(first) && File.Exists(second)),"手动准备源码时需要同时放入 SoloStone.zip 和 Chinese.zip。");
                args+=" -Python "+Quote(python)+(local?" -SourceDirectory "+Quote(offline):" -FetchSources");
                Report("在本机准备工坊",local?"正在读取两个开源项目…":"正在从 GitHub 获取两个固定版本的开源项目…",-1);
            } else Report(action=="Uninstall"?"正在回退":"检查安装","正在核对工坊文件与回退记录…",-1);
            Execute(ps,args,false);
        }
        internal Route SetUp(Route route,string source) {
            CheckKit();
            if(route==Route.Fresh) {
                CheckHearthstone(source);
                RequireClosed(true);
                bool resume=File.Exists(App);
                if(resume)CheckApp();
                string wizard=resume?App:GetFile(UpstreamSetup,SetupUrl,SetupHash,"SoloStone 0.8.1");
                RequireClosed(true);
                Report("请完成 SoloStone 向导","选择刚才的炉石目录，隔离选 AppContainer。完成后关闭向导，暂不启动游戏。",-1);
                OpenProgram(wizard,"",true);
                route=Inspect(true);
                Need(route!=Route.Fresh,"离线副本还未准备好。下次双击可继续上游向导。");
            }
            if(route==Route.Portable) {
                PreparePortable();
                route=Inspect(true);
            }
            if(route==Route.Protect) {
                RequireClosed(false); CheckApp();
                Report("请设置离线隔离","在 SoloStone 中选择 AppContainer，设置完后关闭窗口。",-1);
                OpenProgram(App,"",true);
                route=Inspect(true);
                Need(route!=Route.Protect,"未检测到 AppContainer。请在 SoloStone 中选好隔离方式后再继续。");
            }
            route=Inspect(true);
            CheckApp();
            if(route==Route.Install || route==Route.Resume) {
                RequireClosed(false);
                RunPatch("Install",true,route==Route.Install);
                route=Inspect(true);
            }
            Need(route==Route.Play,"安装尚未完成，请检查原启动器与本地文件。");
            return route;
        }
        internal void Verify(bool allowTools) {
            CheckApp();
            Need(Inspect(true)==Route.Play,"请先完成工坊安装。");
            RunPatch("Verify",allowTools,false);
        }
        internal void Play() {
            RequireClosed(false); CheckApp();
            Need(Inspect(true)==Route.Play,"本机工坊状态发生变化。请重新打开一键启动。");
            Execute(App,"launch --quiet",true);
        }
    }

    internal sealed class Window : Form
    {
        internal readonly PlayerInstall Engine;
        readonly bool menu;
        Route route;
        string source="";
        bool busy,closing;
        readonly Label eyebrow, title, copy, status, details, foot;
        readonly ProgressBar progress;
        readonly Button primary, secondary;
        readonly Button[] actions;
        readonly TextBox trace;
        static readonly Color Navy=Color.FromArgb(25,48,67);
        static readonly Color Blue=Color.FromArgb(20,85,99);
        static readonly Color Ink=Color.FromArgb(27,48,64);
        static readonly Color Muted=Color.FromArgb(77,100,111);
        static readonly Color Paper=Color.FromArgb(249,248,244);
        static Font Face(float size,bool strong=false) { return new Font("Microsoft YaHei UI",size,strong?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel); }
        Label Line(Control parent,int x,int y,int w,int h,string text,float size,Color color,bool strong=false) {
            var label=new Label{Text=text, ForeColor=color, Font=Face(size,strong), BackColor=Color.Transparent,
                AutoSize=false, TextAlign=ContentAlignment.MiddleLeft, UseMnemonic=false};
            label.SetBounds(x,y,w,h);
            parent.Controls.Add(label);
            return label;
        }
        Button MakeButton(int x,int y,int w,int h,string text,bool key,EventHandler click) {
            var btn=new Button{Text=text,ForeColor=key?Color.White:Ink, BackColor=key?Blue:Color.White, Font=Face(key?16:14,key),
                FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand,UseMnemonic=false,TabStop=true};
            btn.SetBounds(x,y,w,h);
            btn.FlatAppearance.BorderSize=key?0:1;
            btn.FlatAppearance.BorderColor=Color.FromArgb(203,212,212);
            btn.Click+=click;
            Controls.Add(btn);
            return btn;
        }
        internal Window(PlayerInstall engine,bool showMenu) {
            Engine=engine; menu=showMenu;
            SuspendLayout();
            AutoScaleMode=AutoScaleMode.Dpi;
            AutoScaleDimensions=new SizeF(96,96);
            Text="单机炉石工坊版 1.1.3";
            Font=Face(15);
            BackColor=Paper;
            FormBorderStyle=FormBorderStyle.FixedSingle;
            MaximizeBox=false; ShowIcon=false; StartPosition=FormStartPosition.CenterScreen;
            ClientSize=new Size(580,458);
            var header=new Panel{BackColor=Navy};
            header.SetBounds(0,0,580,94); Controls.Add(header);
            eyebrow=Line(header,28,12,520,23,"SOLOSTONE    /    WORKSHOP     1.1.3",13,Color.FromArgb(235,201,136),true);
            title=Line(header,26,35,528,47,"单机炉石工坊版",26,Color.White,true);
            copy=Line(this,27,105,526,96,"正在检查本机安装…",16,Ink);
            status=Line(this,27,208,526,27,"核对工坊文件",16,Blue,true);
            details=Line(this,27,235,526,49,"只读取本机版本和安装记录。",14,Muted);
            progress=new ProgressBar{Style=ProgressBarStyle.Marquee,MarqueeAnimationSpeed=24};
            progress.SetBounds(30,287,520,5); Controls.Add(progress);
            primary=MakeButton(29,310,256,48,"继续",true,delegate{BeginPrimary();});
            secondary=MakeButton(297,310,253,48,"关闭",false,delegate{
                if(!busy && route==Route.Fresh && secondary.Text=="选择炉石目录")Choose();
                else if(secondary.Text=="查看详情")ToggleTrace(); else Close();
            });
            actions=new[]{
                MakeButton(29,370,123,37,"打开工坊",false,delegate{RunAction("home");}),
                MakeButton(161,370,123,37,"对局修改器",false,delegate{RunAction("panel");}),
                MakeButton(293,370,123,37,"验证安装",false,delegate{RunAction("check");}),
                MakeButton(425,370,125,37,"回退补丁",false,delegate{RunAction("restore");})};
            foot=Line(this,28,416,526,30,"仅限离线单人使用    ·    补丁不含游戏本体",13,Muted);
            trace=new TextBox{Multiline=true,ReadOnly=true,ScrollBars=ScrollBars.Vertical,Font=Face(13),
                Visible=false,BackColor=Color.White,ForeColor=Ink,BorderStyle=BorderStyle.FixedSingle,WordWrap=true};
            trace.SetBounds(29,111,521,187); Controls.Add(trace);trace.BringToFront();
            primary.Enabled=false; secondary.Enabled=false;
            Options(false);
            Engine.Trace=Log;
            Engine.Report=UpdateStep;
            Shown+=delegate{ RefreshEntry(); };
            FormClosing+=delegate(object sender,FormClosingEventArgs e) {
                if(busy && !closing && e.CloseReason==CloseReason.UserClosing) {
                    e.Cancel=true;WindowState=FormWindowState.Minimized;return;
                }
                closing=true;
            };
            ResumeLayout(true);
        }
        void OnUI(Action a) {
            if(IsDisposed || closing)return;
            if(InvokeRequired) {
                try { BeginInvoke(a); } catch(InvalidOperationException) {}
            } else a();
        }
        void Options(bool on) { foreach(Button b in actions) b.Visible=on; }
        void ToggleTrace() {
            trace.Visible=!trace.Visible; secondary.Text=trace.Visible?"返回提示":"查看详情";
        }
        void Log(string msg) {
            OnUI(delegate {
                if(trace.TextLength>24000)trace.Text=trace.Text.Substring(trace.TextLength-13000);
                trace.AppendText(msg+Environment.NewLine);
            });
        }
        void UpdateStep(string line,string info,int value) {
            OnUI(delegate{
                status.Text=line; details.Text=info;
                progress.Visible=value!= -2;
                progress.Style=value<0?ProgressBarStyle.Marquee:ProgressBarStyle.Continuous;
                if(value>=0)progress.Value=Math.Min(value,100);
            });
        }
        void Work(Action action,Action after) {
            if(busy)return;
            busy=true;
            primary.Enabled=false; secondary.Enabled=false; trace.Visible=false; Options(false);
            foot.Text="请等待当前步骤完成。关闭此窗口会暂时最小化。";
            ThreadPool.QueueUserWorkItem(delegate {
                try {
                    action();
                    OnUI(delegate{busy=false;primary.Enabled=true;secondary.Enabled=true;after();});
                } catch(Exception ex) {
                    OnUI(delegate{Error(ex);});
                }
            });
        }
        void Error(Exception ex) {
            busy=false; primary.Enabled=true;secondary.Enabled=true;Options(false);
            Show(); WindowState=FormWindowState.Normal;
            title.Text="暂未完成";
            Log(ex.ToString());
            var message=ex.Message.Split('\n')[0];
            copy.Text=message.Length>90?message.Substring(0,86)+"…":message;
            UpdateStep("请保留现有文件","可点「查看详情」核对原因。若需要反馈，请先隐去个人路径等信息。",-2);
            primary.Text="重新检查"; secondary.Text="查看详情";
            foot.Text="工坊不会自动关闭游戏，也不会自动修改系统安全设置。";
        }
        internal void RefreshEntry() {
            title.Text="检查本机环境";
            copy.Text="读取版本、离线安装与工坊记录。";
            UpdateStep("检查工坊补丁","请保留整个解压目录。",-1);
            Work(delegate{
                Engine.CheckKit();
                route=Engine.Inspect(true);
                if(route==Route.Fresh) {
                    source="";
                    foreach(string candidate in PlayerInstall.Candidates()) {
                        try {PlayerInstall.CheckHearthstone(candidate); source=candidate; break;}
                        catch(Exception ex){Log(ex.Message);}
                    }
                } else if(route!=Route.Portable) Engine.CheckApp();
            },delegate{
                ShowRoute(route);
                if(route==Route.Play && !menu && Engine.HasPowerShell) RunAction("game");
            });
        }
        internal void ShowRoute(Route state) {
            route=state;
            Options(false);
            primary.Text="开始准备";secondary.Text="关闭";
            foot.Text="非官方离线单人工坊    ·    仅适配指定的 37.0.0 或 37.2.2 客户端";
            if(route==Route.Portable) {
                title.Text="已识别 SoloStone 解压版";
                copy.Text="直接沿用已有单机副本和存档，无需重装。\n首次联网获取上游启动器和工坊工具，约 170 MB。\n如出现隔离选项，选 AppContainer 后关闭向导。";
                UpdateStep("请先退出游戏和 SoloStone","点「开始准备」继续。不会替换你原来解压的启动器。",-2);
            } else if(route==Route.Fresh || route==Route.Protect) {
                bool fresh=route==Route.Fresh;
                title.Text=fresh?"首次使用":"先完成离线隔离";
                copy.Text=fresh?
                    "先退出炉石和战网。首次联网下载约 165 MB。\n在 SoloStone 向导里选同一个炉石目录。\n第 4 步选 AppContainer，完成后关闭向导即可继续。":
                    "检测到 SoloStone。请在原启动器里选择 AppContainer 隔离，完成后关闭原窗口。工坊会继续获取必要工具并在本机准备补丁。";
                if(fresh) {
                    secondary.Text="选择炉石目录";
                    if(source.Length==0) {
                        primary.Text="选择 Hearthstone.exe";secondary.Text="关闭";
                        UpdateStep("请指定本机的炉石传说","未自动找到匹配的游戏。工坊不提供客户端，也不会将本体上传。",-2);
                    } else UpdateStep("已找到匹配的炉石传说",source,-2);
                    foot.Text="请预留独立副本所需空间。工坊安装不会写入原游戏目录。";
                } else UpdateStep("尚未安装工坊","手动选择隔离方式前，请先阅读上游向导的提示。",-2);
            } else if(route==Route.Install || route==Route.Resume){
                title.Text=route==Route.Install?"准备工坊版":"重新启用工坊";
                copy.Text=route==Route.Install?
                    "已找到匹配的 SoloStone 0.8.1 离线副本。\n首次联网获取便携工具和两个开源项目（约 150 MB）。\n工坊在本机编译，备份并安装到这份离线副本。":
                    "已找到本机工坊记录。继续后会校验已生成的文件，重新安装工坊补丁。缺少便携工具时会从上游获取。";
                UpdateStep("请先退出游戏和 SoloStone","安装和回退不会写入个人存档。正常游戏会保存进度。",-2);
            } else {
                title.Text="单机炉石工坊版";
                copy.Text="第一次请先进游戏，等牌表生成。\n想给自己或电脑换牌，打开「对局修改器」。";
                primary.Text=Engine.HasPowerShell?"开始游戏":"准备工具并启动";
                UpdateStep(Engine.HasPowerShell?"工坊已安装":"需要首次准备便携工具",
                    Engine.HasPowerShell?"启动前自动核验本地文件。游戏中可另开菜单使用对局修改器。":
                    "继续需要从 GitHub 获取 PowerShell 7（约 106 MB），随后核验本机安装。",-2);
                Options(Engine.HasPowerShell);
                foot.Text="「打开工坊」可查看版本与署名。回退补丁前请先退出游戏。";
            }
        }
        void Choose() {
            using(var dlg=new OpenFileDialog{Title="请选择本机炉石传说目录中的 Hearthstone.exe",
                  Filter="炉石传说|Hearthstone.exe",CheckFileExists=true,RestoreDirectory=true,Multiselect=false}) {
                if(source.Length>0)dlg.InitialDirectory=source;
                if(dlg.ShowDialog(this)!=DialogResult.OK)return;
                try {
                    PlayerInstall.Need(Path.GetFileName(dlg.FileName).Equals("Hearthstone.exe",StringComparison.OrdinalIgnoreCase),"请选择 Hearthstone.exe。");
                    var selected=Path.GetDirectoryName(dlg.FileName);
                    PlayerInstall.CheckHearthstone(selected);
                    source=selected; ShowRoute(Route.Fresh);
                } catch(Exception ex) {MessageBox.Show(this,ex.Message,Text,MessageBoxButtons.OK,MessageBoxIcon.Information);}
            }
        }
        void BeginPrimary() {
            if(busy)return;
            if(primary.Text=="重新检查"){RefreshEntry();return;}
            if(route==Route.Fresh && source.Length==0){Choose();return;}
            if(route==Route.Play){RunAction("game");return;}
            string selected=source;
            Route start=route;
            title.Text="首次准备";
            copy.Text=(route==Route.Fresh?"炉石目录  "+selected+"\n第 4 步选 AppContainer。完成后关闭向导，不要在向导里启动游戏。":
                "将补丁装入独立离线副本。请等待工具校验、编译与部署完成。");
            UpdateStep("正在准备","所需时间取决于网络和本机性能。",-1);
            Work(delegate{Engine.SetUp(start,selected);},delegate{
                if(menu)ShowRoute(Route.Play);
                else RunAction("game");
            });
        }
        void RunAction(string action) {
            if(busy)return;
            if(action=="restore" && MessageBox.Show(this,
                "要还原安装前的插件和配置吗？\n请先退出游戏和相关工具。存档、独立工具与回退备份都会保留。",
                "确认回退工坊版 1.1.3",MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes)return;
            title.Text=action=="game"?"正在启动游戏":(action=="restore"?"回退工坊补丁":"验证本机文件");
            copy.Text=action=="game"?"正在检查离线副本。通过后将由 SoloStone 启动游戏。":"请稍候，正在核对工坊安装与回退记录。";
            UpdateStep("检查安装","正在读取本机文件…",-1);
            Work(delegate{
                if(action=="restore"){
                    PlayerInstall.RequireClosed(false); Engine.RunPatch("Uninstall",false,false);
                    PlayerInstall.Need(Engine.Inspect(true)==Route.Resume,"请核对回退记录。");
                    return;
                }
                Engine.Verify(action=="game");
                if(action=="home")PlayerInstall.OpenProgram(Engine.InstalledHome,"",false);
                if(action=="panel")PlayerInstall.OpenProgram(Engine.Panel,"",false);
                if(action=="game") {
                    OnUI(delegate{Hide();});
                    Engine.Play();
                }
            },delegate{
                if(action=="game"||action=="home"||action=="panel"){closing=true;Close();return;}
                if(action=="restore"){
                    ShowRoute(Route.Resume);
                    title.Text="已回退到安装前";
                    copy.Text="已还原工坊安装前的插件与配置。存档和独立工具仍在本机。\n需要再次启用工坊时，可点下方按钮。";
                    primary.Text="重新安装";
                } else {
                    ShowRoute(Route.Play); UpdateStep("校验通过","工坊工具、插件、配置和恢复副本均与本机记录一致。",100);
                }
            });
        }
    }
    public static class QuickStart
    {
        public static string Check(string kit) {
            var engine=new PlayerInstall(kit,Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData));
            engine.CheckKit();
            return "PASS 1.1.3 package  "+PlayerInstall.Package;
        }
        public static void Run(string kit,bool showMenu) {
            Application.EnableVisualStyles();
            var engine=new PlayerInstall(kit,Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData));
            using(var window=new Window(engine,showMenu)) Application.Run(window);
        }
    }
}
