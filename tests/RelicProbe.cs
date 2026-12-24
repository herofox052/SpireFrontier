// Native integration run, compiled only for -p:FrontierTest=true.
// --sf-check=relicscan0..3 tests the four tiers in separate disposable games.
using System.Text.Json;
using Godot;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

internal static class RelicProbe
{
    private static bool Due(string text,int t)
    {
        if(text.StartsWith("首回合"))return t==1;
        if(text.StartsWith("第2回合"))return t==2;
        if(text.StartsWith("第3回合"))return t==3;
        if(text.StartsWith("每逢偶数") || text.StartsWith("每2回合") || text.StartsWith("每两回合"))return t%2==0;
        if(text.StartsWith("每3回合") || text.StartsWith("每三回合"))return t%3==0;
        throw new Exception("Unrecognized timing "+text);
    }

    internal static async Task Run(Player player,Creature foe,int tier)
    {
        using var stream=typeof(BiomeRelic).Assembly.GetManifestResourceStream("active_relics.json")!;
        using var defs=JsonDocument.Parse(stream);
        var catalog=defs.RootElement.EnumerateObject().ToArray();
        var request=JsonSerializer.SerializeToElement(new {relics=catalog.Select(r=>new {id=r.Name,tier,charges=2})});
        var equipped=BiomeRelic.Equipped(request);
        var ctx=new ThrowingPlayerChoiceContext();
        var hero=player.Creature;
        var pc=player.PlayerCombatState!;
        if(catalog.Length!=141 || equipped.Count!=catalog.Length)throw new Exception("Missing relics");
        int attacks=0, triggers=0;
        for(int i=0;i<catalog.Length;i++)
        {
            var (id,spec)=(catalog[i].Name,catalog[i].Value);
            int n=spec.GetProperty("power")[tier].GetInt32();
            string text=spec.GetProperty("text").GetString()!.Replace(" ","");
            var relic=equipped[i];
            void Check(bool ok,string why)
            {
                if(!ok)throw new Exception($"{id}:{tier} {why} tooltip={text}");
            }
            foreach(var unit in new[]{foe,hero})
            {
                foreach(var power in unit.Powers.ToArray())await PowerCmd.Remove(power);
                if(unit.Block>0)await CreatureCmd.LoseBlock(ctx,unit,unit.Block,null);
            }
            if(pc.Hand.Cards.Count>5)await CardCmd.Discard(ctx,pc.Hand.Cards.ToArray());
            if(pc.Stars>0)await PlayerCmd.LoseStars(pc.Stars,player);
            hero.SetCurrentHpInternal(15);
            foe.SetCurrentHpInternal(foe.MaxHp);
            // The host's strength must never be counted in any of these hits.
            await PowerCmd.Apply<StrengthPower>(ctx,hero,3,hero,null);
            if(id is "fault" or "bone_dirk")await CreatureCmd.GainBlock(hero,7,ValueProp.Unpowered,null);
            if(id is "red_anvil" or "star_maw")await PlayerCmd.GainStars(7,player);
            if(id=="spring_punch")await PowerCmd.Apply<SfWet>(ctx,hero,2,foe,null);
            if(id=="rescue_call")await PowerCmd.Apply<ArtifactPower>(ctx,foe,1,foe,null);
            if(id=="bog_spider")await PowerCmd.Apply<PoisonPower>(ctx,foe,1,hero,null);
            if(id=="return_bridge")await PowerCmd.Apply<SfStarDust>(ctx,hero,3,foe,null);
            if(id is "alchemy_ring" or "cap_band")await PowerCmd.Apply<SfShock>(ctx,hero,2,foe,null);
            if(id is "alchemy_ring" or "cryo_timer")await PowerCmd.Apply<SfRime>(ctx,hero,2,foe,null);
            if(id is "alchemy_ring" or "tear_flame" or "cinder_cup")await PowerCmd.Apply<SfScorch>(ctx,hero,2,foe,null);
            if(id=="sun_dial")await PowerCmd.Apply<SfOverflow>(ctx,hero,1,foe,null);
            if(id=="clock_gong")await PowerCmd.Apply<SfLag>(ctx,hero,1,foe,null);
            if(id=="titan_pulse")await PowerCmd.Apply<DoomPower>(ctx,hero,2,foe,null);
            int hand=pc.Hand.Cards.Count, before=hero.Block;
            var energy=pc.Energy;
            var stars=pc.Stars;
            if(relic.Passive)
            {
                for(int t=1;t<=6;t++)Check(BiomeRelic.Charge.Due(id,t)==Due(text,t),"timing "+t);
                for(int t=1;t<=6;t++)
                {
                    await relic.StartTurn(player,false);
                    if(Due(text,t))break;
                }
                triggers++;
            }
            else await relic.Fire(player);
            int lost=foe.MaxHp-foe.CurrentHp;
            int expected=id switch {
                "bone_horn"=>5,
                "grove_bow" or "bog_sting" or "tide_fork" or "rotor_heart" or "bog_spider"=>2*n,
                "fault" or "bone_dirk"=>n+7,
                "spring_punch"=>7*n/10,
                "star_maw"=>n+10,
                "red_anvil"=>n+12,
                "gale_conch"=>(int)(6*(1+.15m*n)),
                "eclipse_drive"=>(int)(8*(1+.1m*n)),
                _=>text.Contains("造成")?n:0
            };
            if(expected>0)attacks++;
            Check(lost==expected,$"expected damage {expected}, got {lost}");
            if(text.Contains("格挡") && id is not ("fault" or "bone_dirk"))
            {
                int guard=id switch {"seed_heart"=>5,"spring_punch"=>expected,"fleet_key"=>n+2,_=>n};
                Check(hero.Block-before==guard,$"block {hero.Block-before}, expected {guard}");
            }
            if(text.Contains("回复"))Check(hero.CurrentHp==15+n,"heal");
            if(text.Contains("抽"))Check(pc.Hand.Cards.Count-hand==(text.Contains("抽1张")?1:n),"draw");
            if(text.Contains("点能量"))Check(pc.Energy-energy==(text.Contains("1点能量")?1:n),"energy");
            if(text.Contains("蓝星"))Check(pc.Stars-stars==(id switch {"red_anvil"=>-3,"star_maw"=>0,"return_bridge"=>3,_=>n}),"stars");
            if(text.Contains("力量"))Check(hero.GetPowerAmount<StrengthPower>()==3+n,"strength");
            if(text.Contains("敏捷"))Check(hero.GetPowerAmount<DexterityPower>()==(text.Contains("1点敏捷")?1:n),"dexterity");
            if(text.Contains("活力"))Check(hero.GetPowerAmount<VigorPower>()==n,"vigor");
            if(text.Contains("多层护甲"))Check(hero.GetPowerAmount<PlatingPower>()==n,"plating");
            if(text.Contains("荆棘"))Check(hero.GetPowerAmount<ThornsPower>()==(id=="thorn_coil"?2:n),"thorns");
            if(text.Contains("人工制品") && id!="rescue_call")Check(hero.GetPowerAmount<ArtifactPower>()==n,"artifact");
            if(text.Contains("易伤"))Check(foe.GetPowerAmount<VulnerablePower>()==(text.Contains("1层易伤")?1:n),"vulnerable");
            if(text.Contains("层虚弱"))Check(foe.GetPowerAmount<WeakPower>()==(text.Contains("1层虚弱")?1:id=="night_snare"?2:n),"weak");
            if(text.Contains("层视野受限"))Check(foe.GetPowerAmount<SfBlind>()==n,"blind");
            if(text.Contains("层潮湿"))Check(foe.GetPowerAmount<SfWet>()==(text.Contains("1层潮湿")?1:n),"wet");
            if(text.Contains("层中毒"))Check(foe.GetPowerAmount<PoisonPower>()==(id=="thorn_beads"?5:n),"poison");
            if(text.Contains("层摇曳"))Check(foe.GetPowerAmount<SfSway>()==n,"sway");
            if(id=="last_bell")Check(foe.GetPowerAmount<DoomPower>()==n,"doom");
            if(id=="gale_boot")Check(hero.GetPowerAmount<SfImbuePower>()==n,"imbue");
            if(id=="thorn_beads")Check(foe.GetPowerAmount<SfImmuneWeakness>()==n,"susceptibility");
            if(id=="red_sun" || id=="sun_scope")Check(foe.GetPowerAmount<SfScorch>()==(id=="sun_scope"?3:n),"scorch");
            Check(!hero.HasPower<SfRime>() && !hero.HasPower<SfShock>() && !hero.HasPower<SfScorch>() &&
                !hero.HasPower<SfOverflow>() && !hero.HasPower<SfLag>() && !hero.HasPower<DoomPower>() && !hero.HasPower<SfStarDust>(),"cleanse");
            if(i%18==17)GD.Print($"SF_TEST RELIC SCAN {tier} checked={i+1}");
        }
        GD.Print($"SF_TEST RELIC SCAN PASS tier={tier} checked={catalog.Length} damage={attacks} passive={triggers}");
    }
}
