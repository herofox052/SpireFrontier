using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Nodes.CommonUi;
using MegaCrit.Sts2.Core.Nodes.Potions;
using MegaCrit.Sts2.Core.Platform;
using MegaCrit.Sts2.Core.Runs;

namespace SpireFrontier;

internal sealed partial class EngineSession
{
    // Local combat IDs are synthetic. A Steam lookup on any of them returns
    // the wrong account. Seat names come from this client's expedition roster.
    private string[] _names=[];
    internal static string PublicName(string name) => name.Replace("捏奥","涅奥").Replace("特兹卡塔拉","特兹塔卡拉");
    internal string DisplayName(Player actor)
    {
        if(StoryName(actor) is {Length:>0} story)return PublicName(story);
        if(!_roster.TryGetValue(actor,out int seat))return "同行者";
        if(seat>=0 && seat<_names.Length && !string.IsNullOrWhiteSpace(_names[seat]))return _names[seat];
        return actor==Player ? "游荡者" : $"{seat+1}P";
    }
    internal string? DisplayName(ulong id)
    {
        var p=State?.Players.FirstOrDefault(a=>a.NetId==id);
        return p==null ? null : DisplayName(p);
    }
}

[HarmonyPatch]
internal static class ExpeditionBar
{
    // Both the plain and BBCode versions use this entry point. Let the
    // original wrapper escape Steam nicknames before rich-text formatting.
    [HarmonyPrefix,HarmonyPatch(typeof(PlatformUtil),nameof(PlatformUtil.GetPlayerNameRaw))]
    private static bool PlayerName(ulong playerId,ref string __result)
    {
        if(EngineSession.Current?.DisplayName(playerId) is not {} name)return true;
        __result=name;
        return false;
    }

    [HarmonyPostfix,HarmonyPatch(typeof(NTopBar),nameof(NTopBar.Initialize))]
    private static void TopBar(NTopBar __instance,IRunState runState)
    {
        if(EngineSession.Current?.State!=runState)return;
        // The tower re-enables individual icons on RoomEntered. Suppress
        // their parent too, leaving the expedition map and deck usable.
        __instance.RoomIconsContainer.Hide();
        __instance.BossIcon.Hide();
        __instance.Gold.Hide();
        var rack=__instance.PotionContainer;
        if(rack.Holders.Count>8)InstallPages(rack);
    }

    [HarmonyPostfix,HarmonyPatch(typeof(NPotionContainer),"GrowPotionHolders")]
    private static void Resize(NPotionContainer __instance)
    {
        if(EngineSession.Active && __instance.Holders.Count>8)InstallPages(__instance);
    }

    // Do not reindex the potion list or move the actual holder nodes.
    // Their original popups, targeting and multiplayer slot IDs stay intact.
    private static void InstallPages(NPotionContainer rack)
    {
        var row=rack.GetNode<Control>("MarginContainer/PotionHolders");
        const int width=8;
        if(row.GetNodeOrNull<Button>("SfNext") is {} next)
        {
            row.MoveChild(next,2);
            Refresh(row,rack,0);
            return;
        }
        Button Arrow(string name,string text,string help)
        {
            var b=new Button{Name=name,Text=text,TooltipText=help,CustomMinimumSize=new Vector2(42,45),
                SizeFlagsVertical=Control.SizeFlags.ShrinkCenter,MouseDefaultCursorShape=Control.CursorShape.PointingHand,
                FocusMode=Control.FocusModeEnum.None};
            b.AddThemeFontSizeOverride("font_size",30);
            b.AddThemeColorOverride("font_color",new Color("fbd28d"));
            row.AddChild(b);
            return b;
        }
        var prev=Arrow("SfPrev","‹","上一页药水");
        row.MoveChild(prev,0);
        var count=new Label{Name="SfPage",CustomMinimumSize=new Vector2(68,44),
            HorizontalAlignment=HorizontalAlignment.Center,VerticalAlignment=VerticalAlignment.Center,
            MouseFilter=Control.MouseFilterEnum.Ignore};
        count.AddThemeFontSizeOverride("font_size",21);
        count.AddThemeColorOverride("font_color",new Color("f8deb0"));
        row.AddChild(count);
        row.MoveChild(count,1);
        var forward=Arrow("SfNext","›","下一页药水");
        row.MoveChild(forward,2);
        prev.Pressed+=()=>Refresh(row,rack,-1);
        forward.Pressed+=()=>Refresh(row,rack,1);
        Refresh(row,rack,0);

        static void Refresh(Control row,NPotionContainer rack,int delta)
        {
            int pages=(rack.Holders.Count+width-1)/width;
            int current=row.GetMeta("sf_page",0).AsInt32();
            int page=(current+delta+pages)%pages;
            row.SetMeta("sf_page",page);
            row.GetNode<Label>("SfPage").Text=$"{page+1}/{pages}";
            for(int i=0;i<rack.Holders.Count;i++)rack.Holders[i].Visible=i/width==page;
        }
    }
}
