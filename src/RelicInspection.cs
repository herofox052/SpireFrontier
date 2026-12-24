using System.Runtime.CompilerServices;
using System.Text.RegularExpressions;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.addons.mega_text;
using MegaCrit.Sts2.Core.Entities.Relics;
using MegaCrit.Sts2.Core.HoverTips;
using MegaCrit.Sts2.Core.Localization;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Relics;
using MegaCrit.Sts2.Core.Nodes.HoverTips;
using MegaCrit.Sts2.Core.Nodes.Screens.InspectScreens;

namespace SpireFrontier;

// Use the game's actual inspector (including its animation, arrow navigation,
// hotkeys and backstop). Only the instance on the expedition overlay reads
// expedition rows. No fake relics enter the run, unlocks or save files.
[HarmonyPatch]
internal sealed class RelicInspection
{
    private static readonly ConditionalWeakTable<NInspectRelicScreen,RelicInspection> Instances=new();
    private static readonly RelicRarity[] Frames=[RelicRarity.Common,RelicRarity.Uncommon,RelicRarity.Rare,RelicRarity.Ancient];
    private static readonly Action<NInspectRelicScreen,RelicRarity> PaintFrame=
        AccessTools.MethodDelegate<Action<NInspectRelicScreen,RelicRarity>>(AccessTools.Method(typeof(NInspectRelicScreen),"SetRarityVisuals"));
    private static readonly Regex Numbers=new(@"[0-9]+(?:[.][0-9]+)?%?");
    private static string Highlight(string effect)=>Numbers.Replace(effect,"[blue]$0[/blue]");
    private Godot.Collections.Array? _items;
    private bool _combat;
    private NInspectRelicScreen? _screen;
    private readonly CanvasLayer _view;
    private RelicInspection(CanvasLayer view)=>_view=view;
    internal static void Bind(CanvasLayer view)
    {
        var adapter=new RelicInspection(view);
        view.Set("inspect_relic",Callable.From<int,Godot.Collections.Array,bool,bool>(adapter.Open));
        view.Set("tip_relic",Callable.From<Control,string,string,string,bool>(adapter.Hover));
    }

    private bool Hover(Control owner,string id,string title,string text)
    {
        if(id.Length==0)
        {
            NHoverTipSet.Remove(owner);
            return true;
        }
        if(_screen?.Visible==true || !owner.IsVisibleInTree())return false;
        string key="SPIREFRONTIER.GEAR."+id;
        var table=LocManager.Instance.GetTable("relics");
        if(!table.HasEntry(key))table.MergeWith(new Dictionary<string,string>{{key,title}});
        var tip=new HoverTip(new LocString("relics",key),Highlight(text));
        var set=NHoverTipSet.CreateAndShow(owner,tip);
        if(set!=null)
        {
            // Camp and the field atlas are drawn on an independent canvas.
            if(owner.GetCanvasLayerNode()==_view)set.Reparent(_view,false);
            var bounds=owner.GetGlobalRect();
            set.SetAlignmentBelow(bounds.Position+new Vector2(0,bounds.Size.Y+10));
        }
        return true;
    }

    private bool Open(int index,Godot.Collections.Array keys,bool combat)
    {
        int size=keys.Count;
        if(index<0 || index>=size || _screen?.Visible==true)return false;
        if(_screen==null)
        {
            _screen=NInspectRelicScreen.Create();
            if(_screen==null)return false;
            _screen.Name="ExpeditionRelicInspection";
            _screen.Hide();
            _view.AddChild(_screen);
            Instances.Add(_screen,this);
            _screen.VisibilityChanged+=()=>{if(!_screen.Visible)_items=null;};
        }
        _items=keys;
        _combat=combat;
        _screen.MoveToFront();
        // Open only uses these for the list count and initial IndexOf.
        // One distinct reference preserves the chosen slot for duplicate items.
        var marker=ModelDb.Relic<Anchor>();
        var pages=Enumerable.Repeat<RelicModel>(marker,size).ToArray();
        pages[index]=marker.ToMutable();
        _screen.Open(pages,pages[index]);
        return true;
    }

    [HarmonyPrefix,HarmonyPatch(typeof(NInspectRelicScreen),"UpdateRelicDisplay")]
    private static bool Render(NInspectRelicScreen __instance,int ____index)
    {
        if(!Instances.TryGetValue(__instance,out var gallery))return true;
        if(gallery._items==null || (uint)____index>=(uint)gallery._items.Count)return false;
        var row=gallery._view.Get("gear_ui").AsGodotObject().Call("page",____index,gallery._items,gallery._combat).AsGodotDictionary();
        if(!row.ContainsKey("tier")){GD.PrintErr("[SpireFrontier] Missing relic page ",____index);return false;}
        var icon=__instance.GetNode<TextureRect>("%RelicImage");
        int tier=row["tier"].AsInt32();
        var id=row["id"].AsString();
        var model=row["custom"].AsBool()?null:ModelDb.AllRelics.FirstOrDefault(r=>r.Id.Entry.Equals(id,StringComparison.OrdinalIgnoreCase));
        icon.Texture=model?.BigIcon??row["texture"].As<Texture2D>();
        icon.Material=row["material"].As<Material>();
        icon.ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize;
        icon.StretchMode=TextureRect.StretchModeEnum.Scale;
        icon.SelfModulate=Colors.White;
        __instance.GetNode<MegaLabel>("%RelicName").SetTextAutoSize(row["name"].AsString());
        __instance.GetNode<MegaLabel>("%Rarity").SetTextAutoSize(row["rarity"].AsString());
        __instance.GetNode<MegaRichTextLabel>("%RelicDescription").SetTextAutoSize(Highlight(row["text"].AsString()));
        var flavor=row["note"].AsString();
        if(flavor.Length==0 && model!=null)
        {
            flavor=model.Flavor.GetFormattedText();
            if(flavor.Contains("未来揭晓") || flavor.Contains("coming soon",StringComparison.OrdinalIgnoreCase))flavor="";
        }
        __instance.GetNode<MegaRichTextLabel>("%FlavorText").SetTextAutoSize(flavor);
        PaintFrame(__instance,Frames[tier]);
        NHoverTipSet.Clear();
        return false;
    }
}
