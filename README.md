# 余烬远征 · SpireFrontier

《余烬远征》是《杀戮尖塔 2》的 **1–4 人搜打撤模组**。你扮演一名被涅奥救下的游荡者，从营地出发，穿过八张可以自由折返的地图，寻找失散的旅人。

出发前，自由搭配牌组、遗物和药水。途中可以搜刮物资、追查任务线索。背包快满时，是原路折返，还是再去挑战一位首领？**安全撤离，才能保住这一趟搜到的物资。** 即使在野外倒下，带有「归火」的卡牌仍会保留。

回到营地，向旅人学习卡牌，用带回的材料修复卡牌、酿造药水、打造遗物。随着伙伴归来，新的委托和通往塔顶的线索也会逐渐出现。

和 Steam 好友组队时，你们可以分头探索、各自战斗和撤离。赶到同伴正在交战的地点，就能在下一回合加入战斗。

## 安装

1. 在 Steam 安装《杀戮尖塔 2》，订阅并启用 [BaseLib](https://steamcommunity.com/sharedfiles/filedetails/?id=3737335127)。当前验证环境为 Windows、游戏 public-beta v0.115.0 和 BaseLib 3.4.10。
2. 退出游戏。在 Steam 库中右键游戏，选择「管理 → 浏览本地文件」，打开游戏目录下的 `mods` 文件夹。没有就新建一个。
3. 将 `SpireFrontier-*.zip` 解压到 `mods`。确认 `mods/SpireFrontier/` 内直接包含下面四个文件。

   ```text
   SpireFrontier.json
   SpireFrontier.dll
   SpireFrontier.pck
   cards.csv
   ```

4. 从 Steam 启动游戏，在模组设置中启用「余烬远征」，按提示重启。回到主菜单，点击「余烬远征」或按 **F8** 进入。

**从源码安装**　GitHub 的 Download ZIP 是源码。只有源码时，请按[构建指南](DEVELOPMENT.md#从干净仓库构建)生成安装文件，再将整个 `artifacts/SpireFrontier` 文件夹复制到 `mods`。

**更新与联机**　更新前备份自行修改过的 `cards.csv`。队友应使用相同的游戏、模组和卡牌表。Watcher 为可选联动，仅观者卡池需要，组队时请保持启用状态一致。
