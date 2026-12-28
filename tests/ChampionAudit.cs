#:property EnableSourceControlManagerQueries=false
#:property PublishAot=false
// From the development repo, after a build (requires .NET SDK 10):
// dotnet run --file tests/ChampionAudit.cs -- artifacts/SpireFrontier/SpireFrontier.dll
// Read-only. Inspects move metadata without running a game or loading a profile.
using System.Collections;
using System.Reflection;
using System.Runtime.Loader;
using System.Text.Json.Nodes;

if(args.Length!=1)throw new ArgumentException("Expected the built SpireFrontier.dll");
var config=Read("local.json");
var native=Path.Combine(config["game"]!.GetValue<string>(),"data_sts2_windows_x86_64");
var lib=config["baseLib"]!.GetValue<string>();
var loader=AssemblyLoadContext.Default;
loader.Resolving+=(context,id)=>{
    foreach(string dir in new[]{native,lib})
    {
        string path=Path.Combine(dir,id.Name+".dll");
        if(File.Exists(path))return context.LoadFromAssemblyPath(path);
    }
    return null;
};
var game=loader.LoadFromAssemblyPath(Path.Combine(native,"sts2.dll"));
var mod=loader.LoadFromAssemblyPath(Path.GetFullPath(args[0]));
var table=mod.GetType("SpireFrontier.ChampionTactics",true)!;
var plans=(IDictionary)table.GetField("Plans",BindingFlags.NonPublic|BindingFlags.Static)!.GetValue(null)!;
var expected=new Dictionary<string,string>();
var covered=new HashSet<string>();
var wild=Data("wildlife");
using var embedded=mod.GetManifestResourceStream("wildlife.json")!;
Require(JsonNode.DeepEquals(wild,JsonNode.Parse(embedded)),"Installed test DLL has stale move data");
var statics=BindingFlags.NonPublic|BindingFlags.Static;
var ink=mod.GetType("SpireFrontier.ElementIntent",true)!;
var parse=mod.GetType("SpireFrontier.FoundryElements",true)!.GetMethod("Parse",statics)!;
string Hint(string tag,int chime=0)=>(string)ink.GetMethod("Hint",statics)!.Invoke(null,[tag,chime])!;
int Bits(string tag)=>Convert.ToInt32(parse.Invoke(null,[tag]));
var attacks=new Dictionary<string,HashSet<string>>();
int moveCount=0;
foreach(var (unit,value) in wild.AsObject())
{
    var cycle=value!["moves"]!.AsArray();
    var moves=cycle.Concat(value["phase"]?.AsArray()??new JsonArray())
        .Concat(cycle.Select(m=>m!["first"]).OfType<JsonNode>()).ToArray();
    moveCount+=moves.Length;
    var types=attacks[unit]=[];
    foreach(var move in moves)
    {
        if(move!["damage"]?.GetValue<int>() is not >0)continue;
        if(move["element"]?.GetValue<string>() is not {Length:>0} tag)continue;
        var parts=tag.Split('+');
        Require(parts.All(p=>Bits(p)>0) && Bits(tag)==parts.Select(Bits).Aggregate((a,b)=>a|b) &&
            Hint(tag).Length>0,unit+" unknown element "+tag);
        types.UnionWith(parts);
    }
    if(moves.Any(m=>m!["strength"]?.GetValue<int>()>0))
        Require(moves.Any(m=>m!["damage"]?.GetValue<int>()>0),unit+" has no attack for strength");
    if(moves.Any(m=>m!["dexterity"]?.GetValue<int>()>0))
        Require(moves.Any(m=>m!["block"]?.GetValue<int>()>0),unit+" has no block for dexterity");
}
string ferry=wild["ghost_skiff"]!["moves"]![0]!["element"]!.GetValue<string>();
Require(Bits(ferry)==(Bits("wind")|Bits("doom")) && Hint(ferry,2).Contains("风＋灾厄") &&
    Hint(ferry,2).Contains("2点格挡") && !Hint("doom",2).Contains("风鸣") &&
    !Hint(ferry).Contains("风鸣"),"Ferry tooltip has drifted from wind + doom");
Require(Hint("wind+doom+dark").Contains("风＋灾厄＋暗") && Hint("wind+unknown")=="","mixed attributes");
var needed=new Dictionary<string,string>{{"风鸣","wind"},{"浓缩毒液","poison"},{"暗能量涌动","dark"},
    {"凝岩","earth"},{"燃烧增幅","fire"}};
var nativeTypes=new Dictionary<string,string>{
    {"PhantasmalGardener","dark"},{"SoulFysh","dark"},{"LagavulinMatriarch","dark"},
    {"FlailKnight","fire"},{"Queen","fire"}};
int synergies=0;
foreach(var filename in "world harbor waste astral hive dune factory ruins".Split())
{
    var data=Data(filename);
    var map=data["maps"]!.AsObject().Single().Value!;
    var pools=map["generator"]!["biomes"]!.AsArray().Prepend(map["pools"]);
    foreach(var pool in pools)
    foreach(string kind in new[]{"elite","boss"})
    foreach(var item in pool![kind]!.AsArray())
    {
        var key=item!.GetValue<string>();
        string encounter=(data["native_encounters"]![key]??wild[key]!["encounter"])!.GetValue<string>();
        expected[encounter]=kind;
    }
}
int custom=0,original=0,icons=0;
foreach(DictionaryEntry entry in plans)
{
    var (encounter,species)=((string,string))entry.Key;
    Require(expected.ContainsKey(encounter),"Rule outside champion pools: "+encounter);
    Require(mod.GetType("SpireFrontier."+encounter)!=null ||
        game.GetType("MegaCrit.Sts2.Core.Models.Encounters."+encounter)!=null,"Unknown encounter "+encounter);
    var slots=new HashSet<string>();
    foreach(var action in (Array)entry.Value!)
    {
        var id=(string)action.GetType().GetProperty("Move")!.GetValue(action)!;
        string context=$"{encounter} / {species} / {id}";
        Require(slots.Add(id),"Duplicate rule "+context);
        if(wild[species] is {} spec)
        {
            int n=spec["moves"]!.AsArray().Count+(spec["phase"]?.AsArray().Count??0)+
                spec["moves"]!.AsArray().Count(x=>x!["first"]!=null);
            Require(Enumerable.Range(0,n).Any(i=>id=="FOREST_"+i+"_MOVE"),"Unknown custom move "+context);
            custom++;
        }
        else
        {
            var unit=game.GetType("MegaCrit.Sts2.Core.Models.Monsters."+species,true)!;
            var method=unit.GetMethod("GenerateMoveStateMachine",BindingFlags.Instance|BindingFlags.NonPublic)!;
            Require(ContainsString(method,id),"Unknown native move "+context);
            original++;
        }
        string Field(string prop,string key)
        {
            var row=action.GetType().GetProperty(prop)!.GetValue(action);
            return row?.GetType().GetProperty(key)?.GetValue(row) as string??"";
        }
        foreach(string need in new[]{needed.GetValueOrDefault(Field("Gain","Name"),""),
            Field("Control","Debuff") switch {"sway"=>"wind","toxin"=>"poison",_=>""}})
        {
            if(need=="")continue;
            // The bishop summons poison attackers. The parasite creates poison via its spore card.
            bool support=need=="poison" && (species=="plague_bishop" && attacks["schism_bloom"].Contains(need) ||
                species=="PhrogParasite" && ((Array)entry.Value!).Cast<object>().Any(rule=>
                rule.GetType().GetProperty("Control")!.GetValue(rule) is {} d &&
                d.GetType().GetProperty("Card")!.GetValue(d) is "pod"));
            Require(support || attacks.GetValueOrDefault(species)?.Contains(need)==true ||
                nativeTypes.GetValueOrDefault(species)==need,"Unusable "+need+" effect: "+context);
            synergies++;
        }
        var intents=(IEnumerable)action.GetType().GetMethod("Preview")!.Invoke(action,null)!;
        int before=icons;
        foreach(var icon in intents)
        {
            string? name=icon.GetType().GetProperty("Label")?.GetValue(icon) as string;
            Require(!string.IsNullOrWhiteSpace(name),"Missing intent label "+context);
            icons++;
        }
        Require(icons>before,"Empty preview "+context);
        covered.Add(encounter);
    }
}
Require(expected.Count==covered.Count,"Missing: "+string.Join(", ",expected.Keys.Except(covered)));
Console.WriteLine($"CHAMPION_AUDIT elite={expected.Values.Count(v=>v=="elite")} boss={expected.Values.Count(v=>v=="boss")} " +
    $"actors={plans.Count} custom={custom} native={original} icons={icons}");

var finale=mod.GetType("SpireFrontier.FinaleTactics",true)!;
string Buff(int form,int turn,string element="",int choice=0)
{
    var id=finale.GetMethod("Select",statics)!.Invoke(null,[form,turn,element,choice]);
    var tactic=finale.GetMethod("Lookup",statics)!.Invoke(null,[id])!;
    return (string)tactic.GetType().GetProperty("Buff")!.GetValue(tactic)!;
}
Require(Buff(4,1)=="浓缩毒液" && Buff(4,7)=="凝岩" && Buff(4,13)=="凝岩","adult hive poison");
Require(Buff(9,1,"water",1)=="暗能量涌动" && Buff(9,1)=="多层护甲" &&
    Buff(9,7,"water",1)=="多层护甲","ship and submerged phase");
Require(Buff(12,4,"earth")=="凝岩" && Buff(12,4,"water")=="多层护甲","moth shell affinity");
Console.WriteLine($"SYNERGY_AUDIT units={attacks.Count} moves={moveCount} elementalEffects={synergies} finale=ok");

// Check both card identities and exercise the scoped IL rewrite against the
// installed native async state machine, without running Godot or a battle.
var flags=BindingFlags.NonPublic|BindingFlags.Static;
var cast=mod.GetType("SpireFrontier.SandseaReflux+Empower",true)!;
var nativeCast=(MethodInfo?)cast.GetMethod("Target",flags)!.Invoke(null,null);
Require(nativeCast!=null,"Aeonglass cast no longer has an async state machine");
var harmony=loader.LoadFromAssemblyPath(Path.Combine(native,"0Harmony.dll"));
var read=harmony.GetType("HarmonyLib.PatchProcessor",true)!.GetMethods()
    .First(m=>m.Name=="GetOriginalInstructions" && m.GetParameters().Length==2 && !m.GetParameters()[1].IsOut);
var body=read.Invoke(null,[nativeCast,null]);
var transformed=(IEnumerable)cast.GetMethod("Replace",flags)!.Invoke(null,[body])!;
var calls=transformed.Cast<object>().Select(op=>op.GetType().GetField("operand")!.GetValue(op)).OfType<MethodInfo>().ToArray();
Require(calls.Count(m=>m.DeclaringType==cast && m.Name=="Deal")==1,"Missing replacement for Aeonglass active Wither");
Require(!calls.Any(m=>m.Name=="AddToCombatAndPreview" && m.GetGenericArguments().Any(t=>t.Name=="Wither")),"Active Wither remains");
foreach(string name in new[]{"SfReflux","SfLastingReflux"})
{
    var type=mod.GetType("SpireFrontier."+name,true)!;
    var card=System.Runtime.CompilerServices.RuntimeHelpers.GetUninitializedObject(type);
    var keywords=((IEnumerable)type.GetProperty("CanonicalKeywords")!.GetValue(card)!).Cast<object>().Select(k=>k.ToString()).ToArray();
    Require(keywords.Contains("Unplayable") && keywords.Contains("Ethereal")==(name=="SfReflux"),"Wrong keywords for "+name);
    Require((bool)type.GetProperty("HasTurnEndInHandEffect")!.GetValue(card)!,"Missing turn-end effect for "+name);
    var vars=((IEnumerable)type.GetProperty("CanonicalVars",BindingFlags.NonPublic|BindingFlags.Instance)!.GetValue(card)!).Cast<object>().Single();
    Require(vars.GetType().GetProperty("Name")!.GetValue(vars) is "Reflux" &&
        vars.GetType().GetProperty("BaseValue")!.GetValue(vars) is 2m,"Wrong initial damage");
}
Console.WriteLine("REFLUX_AUDIT cast=1 passive=ethereal active=persistent damage=2");

static JsonNode Read(string path)=>JsonNode.Parse(File.ReadAllText(path))!;
static JsonNode Data(string name)=>Read(Path.Combine("assets","SpireFrontier","demo",name+".json"));
static void Require(bool pass,string message){if(!pass)throw new InvalidOperationException(message);}
static bool ContainsString(MethodInfo method,string key)
{
    var body=method.GetMethodBody()!.GetILAsByteArray()!;
    for(int i=0;i+4<body.Length;i++)
    {
        // ldstr followed by an inline user string token.
        if(body[i]!=0x72 || body[i+4]!=0x70)continue;
        if(method.Module.ResolveString(BitConverter.ToInt32(body,i+1))==key)return true;
    }
    return false;
}
