using Godot;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Models.Characters;

namespace SpireFrontier;

internal static class CompanionArt
{
    private const string Root=ForestMonster.ArtRoot+"art/";
    private static readonly Dictionary<string,string> Spirits=new()
    {
        ["捏奥"]="neow",["达弗"]="darv",["诺奴佩普"]="nonupeipe",["欧洛巴斯"]="orobas",
        ["佩尔"]="pael",["坦克斯"]="tanx",["特兹卡塔拉"]="tezcatara",["瓦库"]="vakuu"
    };
    internal static NCreatureVisuals? Create(string name,Player player)
    {
        var unit=new Node2D();
        if(Spirits.TryGetValue(name,out var id) || (name=="观者" && player.Character is Ironclad))
        {
            var art=GD.Load<Texture2D>(Root+(id==null?"camp/pilgrim.png":"ancients/"+id+".png"));
            var size=art.GetSize();
            var scale=Math.Min(365/size.X,306/size.Y);
            unit.AddChild(new Sprite2D {Texture=art,Scale=Vector2.One*scale,Position=new(0,-size.Y*scale/2)});
            return PaintedActor.Build("SanctuaryAlly",unit,size.X*scale,size.Y*scale);
        }
        if(name is "铁匠·烬锤" or "药师·芦苇" or "巡林人·萨因")
        {
            // Reuse the same outline and placement as the camp hit target.
            bool smith=name=="铁匠·烬锤";
            var art=GD.Load<Texture2D>(Root+(smith?"camp/smithy.png":"camp/glasshouse.png"));
            var layout=GD.Load<Script>(ForestMonster.ArtRoot+"camp_layout.gd").Call("get_script_constant_map").AsGodotDictionary();
            var row=layout[smith?"SMITHY":"GARDEN"].AsGodotArray().Select(x=>x.AsGodotArray()).First(r=>r[0].AsString()==name);
            var points=row[3].AsGodotArray().Select(x=>x.AsGodotArray()).Select(p=>new Vector2(p[0].AsSingle(),p[1].AsSingle())).ToArray();
            var uv=points.Select(p=>p*art.GetSize()/new Vector2(1672,941)).ToArray();
            float top=points.Min(p=>p.Y),bottom=points.Max(p=>p.Y),lo=points.Min(p=>p.X),hi=points.Max(p=>p.X);
            var scale=280/(bottom-top);
            unit.AddChild(new Polygon2D {Texture=art,Polygon=points,UV=uv,Scale=Vector2.One*scale,Position=new Vector2(-(lo+hi)/2,-bottom)*scale});
            return PaintedActor.Build("CampAlly",unit,(hi-lo)*scale,280);
        }
        unit.Free();
        return null;
    }
}
