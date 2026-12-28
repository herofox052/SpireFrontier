namespace SpireFrontier;

// Use the actual ordered damage tags, including random three-element moves.
// None of the text forecasts extra hits or rolls another element.
internal static class ElementIntent
{
    private static readonly Dictionary<string,(string Name,string Effect)> Types=new()
    {
        ["wind"]=("风","临时失去1点敏捷"),
        ["doom"]=("灾厄","获得等同于未格挡伤害的灾厄"),
        ["poison"]=("毒","获得1层中毒"),
        ["water"]=("水","获得1层潮湿"),
        ["dark"]=("暗","获得1层视野受限"),
        ["light"]=("光","获得1层光能量溢出"),
        ["dust"]=("星尘","获得1层星尘附着"),
        ["fire"]=("火","获得1层灼烧"),
        ["earth"]=("土","获得1层岩石包袱"),
        ["ice"]=("冰","获得1层凝霜"),
        ["volt"]=("雷","获得1层感电")
    };

    internal static bool Known(string tag)
    {
        if(tag.Length is 0 or >24)return false;
        var keys=tag.Split('+');
        return keys.Length<=3 && keys.All(Types.ContainsKey);
    }

    internal static string Names(string tag,string join="＋")=>
        Known(tag)?string.Join(join,tag.Split('+').Select(k=>Types[k].Name)):"";

    internal static string Hint(string tag,int chime)
    {
        if(!Known(tag))return "";
        string lead=tag.Contains('+')?$"每段伤害同时具有{Names(tag)}属性。":$"这是{Names(tag)}属性攻击。";
        string effects=string.Join("，",tag.Split('+').Select(k=>Types[k].Effect));
        string extra=chime>0 && tag.Split('+').Contains("wind")?
            $"\n风鸣使敌人每次造成未被完全格挡的风伤时获得{chime}点格挡。":"";
        return $"{lead}\n每有一段穿透格挡，你就会{effects}。{extra}";
    }
}
