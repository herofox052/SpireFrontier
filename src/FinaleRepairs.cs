using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// Physical damage cannot be cancelled by Artifact. It is a shared debuff
// derived from the boss's components. Replicas only need its amount and HUD.
public sealed class SfStructureDamage() : EssencePower("parts","部位破损",
    "每处破损使受到的攻击伤害增加8%。破坏后至少间隔一整轮，每轮结束最多修好一处。")
{
    public override PowerType Type => PowerType.Debuff;
    public override decimal ModifyDamageMultiplicative(Creature? target,decimal amount,ValueProp props,
        Creature? dealer,CardModel? cardSource,CardPlay? cardPlay) =>
        target==Owner && dealer?.Player!=null && props.HasFlag(ValueProp.Move) ? 1m+.08m*Amount : 1m;
}

public abstract partial class FinaleBoss
{
    private sealed record Fracture(int Part,string Name,int Due);
    private List<Fracture>? _breaks;
    private void SyncFractures()
    {
        if(!Creature.IsAlive)return;
        int count=_breaks?.Count??0;
        var power=Creature.GetPower<SfStructureDamage>();
        if(count==0)power?.RemoveInternal();
        else if(power!=null)power.SetAmount(count);
        else ModelDb.Power<SfStructureDamage>().ToMutable().ApplyInternal(Creature,count);
    }
    protected void FracturePart(int part,string name,int wait=2)
    {
        _breaks??=[];
        if(_breaks.Any(b=>b.Part==part))return;
        _breaks.Add(new(part,name,Turn+Math.Max(2,wait)));
        SyncFractures();
        Announce(name+"已被破坏，敌人受到的攻击伤害增加8%。");
    }
    protected bool IsBroken(int part)=>_breaks?.Any(b=>b.Part==part)==true;
    protected virtual void RestorePart(int part){}
    protected virtual bool CanRestore(int part)=>true;
    private Fracture? NextRepair()=>_breaks?.Where(b=>CanRestore(b.Part)).OrderBy(b=>b.Due).FirstOrDefault();
    private string DamageReport()
    {
        if(NextRepair() is not {} fault)return _breaks?.Count>0?$"  已永久破坏{_breaks.Count}处，受到的攻击伤害增加{8*_breaks.Count}%。":"";
        return $"  破损{_breaks!.Count}处，受到的攻击伤害增加{8*_breaks.Count}%。"+(Turn>=fault.Due
            ? $"本轮结束修复{fault.Name}。":$"第{fault.Due}轮结束修复{fault.Name}。");
    }
    private void RepairOne()
    {
        if(NextRepair() is not {} fault)return;
        if(Turn>=fault.Due)
        {
            _breaks!.Remove(fault);
            RestorePart(fault.Part);
            Announce("已修复"+fault.Name+"。");
        }
        SyncFractures();
    }
}
