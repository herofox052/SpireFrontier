# SpireFrontier 余烬远征

支持一至四人分路的搜打撤原型，当前为 v0.35.0。玩家可独立战斗，也可在下一常规回合加入同伴的战斗。启动、联机和限制详见 [试玩说明](PLAYTEST.md)。

## 0.35.0 终章 · 第九扇门

出发可装备 10 件遗物，先古赐福另计。传说名额从 2 件起，在 10、30 级各增加 1 件。神话从 1 件起，在 20、40 级各增加 1 件。普通和稀有共用总名额。战斗中的药水栏每页显示 8 瓶。出发药水上限从 12 瓶升至 32 瓶，其中传说最多 17 瓶、神话最多 10 瓶。途中拾取的药水可继续使用，回营超出的部分进入储备。

灼热沙漠的「倒悬沙海」已改名为「逆时沙海」。永世沙漏每逢你打出第 6 张牌，将一张带虚无的「流沙倒灌」放进你的手牌。强化时塞入的版本没有虚无。回合结束时，每张留在手中的「流沙倒灌」使你获得 1 层时延并受到 2 点伤害。沙漏每强化一次，本场已有和后续生成的牌都多造成 2 点伤害。

传说卡沿用金色，神话卡采用普通版式和红色饰边。终章首领和部位的基础生命已上调，新增强化、弱化与干扰意图，详见[首领与部位数值](docs/finale/README.md#出招与破坏部位)。

八张远征地图各有一位隐藏首领。击败一张地图内各群落的首领后，回到出发点就能挑战它。首领线索与门钥可跨远征保留。取得首件门钥后回营接受涅奥的委托，集齐八件即可从先古圣所自行选择守门战的顺序。点亮八道门后，登上塔顶挑战建筑师。

八位隐藏首领和八位守门首领各有独立的六帧攻击动作。万船灯母的两种形态分别出招，建筑师本体使用本机游戏提供的 Spine 动画，执笔之手使用独立动作。模组包不含游戏原版的 Spine 资源。

[试玩步骤](PLAYTEST.md) · [首领、门钥与开发者试炼](docs/finale/README.md) · [启动独立试炼](scripts/Start-FinaleDev.ps1)

终章的四人测试使用模拟队伍，尚未由四名真人通过 Steam 跨机验证。

## 0.33.4 远征地图与先古遗物

任务簿用状态标签区分可接取、已接取和可交付的任务。地图保留已发现撤离点的高亮，到达后点击节点上的「安全撤离」。接到需要群落特产的任务时，紫圈会标记可收集的范围。每次远征中，首领首次被击败后，全队可安全通过该节点。

八位先古之民共开放 [95 件神话遗物](docs/ancient-gifts.md)。营地用问号遮住未见过的物资，密林材料换上[新图标](docs/grove-art.md)。水可用于修牌、刻印和酿药，矿物用于打造与炼金。详见[工坊费用](docs/ascent.md#遗物合成与升阶)。

## 0.33.3 营地整备

营地可以清空出战牌组再重新组牌，也可以在牌数不足时升阶、保存。准备和出发按钮会提示还缺几张。远征中仍须随时满足当前等级的牌数下限，到达下限后可直接交换卡牌。

## 0.33.2 背包扩容

常驻背包从 24 格扩到最多 120 格。游荡者达到 42 级提供 84 格，储君回营提供 6 格，巡林人声望升至 28 级共提供 6 格。药水腰带按出发时的装备另算，远征期间可超过 120 格。安全撤离后，超出出发名额或常驻容量的药水会自动存入个人储备。

## 0.33.1 游荡者成长调整

牌组下限每 6 级降低 1 张，36 级起最低 12 张。每次升级增加 1 点生命上限，累计最多增加 40 点。装备等其他来源的生命加成另计。

## 0.33.0 游荡者成长与遗物工坊

新档出战 22 张。初始牌组下限为 18 张，总张数不限。升级会提高生命上限、放宽部分携带限制，并在特定等级增加力量或初始格挡。升级和声望奖励按级弹出。

八图去重后可直接获得 160 种原版遗物，另有 27 种只投放蓝图。加上原创群落遗物，工坊支持 328 种遗物。密林以外每张地图新增 8 张兽印牌，共 56 张，使用游荡者牌框。[成长、兽印和完整配方表](docs/ascent.md)

## 0.32.0 连续追踪

33 条任务线共 346 项，另有序章与 216 份轮换委托。每条线包含一次三段连续行动，地图只标记当前目标。个人续章随声望解锁，已完成的任务可在手册点「回顾」查阅。0.31.0 的已接任务和已招募居民均保留。[章节与进度规则](docs/chronicles.md)

## 0.31.0 远征手册

18 位居民的声望上限提高到 28 级。涅奥在序章外发布 16 条寻访主线，其余居民有 17 条个人支线。各条线可以同时推进。营地有 216 份轮换委托，接受上限为 3 份。五个新增职业共 439 张牌，包含 1,662 个品质版本。观者卡池需要另行启用 Watcher 模组。

[声望、寻访与卡牌规则](docs/chronicles.md)　[安装与组队](PLAYTEST.md)

## 0.30.0 构装体工厂与先古遗迹

从营地选择目的地。构装体工厂有 5 个群落和 35 种遭遇，其中 3 种是「历战假人」的备选挑战。先古遗迹有 6 个群落和 33 种遭遇。两图共新增 33 件原创遗物、49 种材料和 24 个事件。每个群落有两件被动遗物和一件主动遗物。两图各开放 12 件原版遗物和 12 种药水，已有配方跨地图通用。[资料与配方](docs/foundry.md)　[原画与提示词](docs/foundry-art.md)

- 感电最多 4 层。每回合首次被非雷属性攻击打穿格挡时，每层追加 2 点雷伤。触发后保留层数，自身回合结束时减 1。每溢出 1 层，攻击者获得 1 颗闪电充能球。
- 凝霜最多 5 层，每出 1 张牌减 1 层。自身回合结束时每层造成 2 点冰伤，剩余层数保留。溢出使攻击者获得冰霜充能球。
- 充能球以可叠加状态显示。持有者回合结束时，每颗冰霜球提供 2 点格挡，每颗闪电球对一个敌人造成 3 点雷伤。
- 精灵圣所的风、火、土、水、冰、雷、暗七系共用试炼。场上最多三位精灵王，击败一位再补一位。核心掉落只按实际出场的元素判定。
- 泉底倒影从第二回合起重现上一回合的伤害、格挡、治疗和兼容的能力或药水效果，跳过抽牌、选牌、回能等玩家专属操作。
- 联机须所有人更新至当前版本的完整模组，保持 cards.csv 一致，重启游戏后再组队。

## 0.29.0 巢穴与灼热沙漠

营地选图新增两张地图，合计 12 个群落、81 种遭遇、36 件原创遗物与 59 种新增材料。联机请各端一致更新四个文件。[资料与配方](docs/burrow.md)　[原画与提示词](docs/burrow-art.md)

- 凝聚的岩石包袱增加格挡、降低伤害，回合结束清空。灼烧每层造成 2 点火伤，结算后减少 2 层。
- 时延立即扣费，下回合开始才结算。原目标死亡时，该牌失效。
- 实体蜃楼每场借用其他五个群落之一的精英机制，攻击改为水＋风。寄面游魂为土＋暗。

## 0.28.0 星界坟场

第四张地图开放普通区与六个群落，共 45 种遭遇、18 件原创遗物和 6 个遗迹事件。标注「光＋星尘」的攻击每段只造成一次伤害，打穿格挡时同时叠加光能量溢出和星尘附着。四张地图的构造体入场自带一层人工制品。

[群落、招式与制作配方](docs/astral.md) · [美术图集与生成提示词](docs/astral-art.md)

## 0.27.1 暗港与腐败荒原

12 个群落共调整 [17 个敌人意图](docs/encounter-tactics.md)。加入「溺水」「噬光」「孢囊」「迷途」四张原创状态牌。悬停减益或状态牌图标可以看见具体效果与目标牌堆。

## 0.27.0 腐败荒原

营地出发按钮左侧可在密林、暗港和腐败荒原之间切换。荒原有 49 种遭遇、六个群落专属事件、18 件原创遗物与 24 种原版物品。参见[怪物与配方表](docs/waste.md)。

## 0.26.0 暗港

联机时目的地随队长同步。见[暗港地图、敌人、事件与 42 份配方](docs/harbor.md)。旧档可以继续使用，寻找静默猎手的第六至第八步改在暗港完成。

## 从干净仓库构建

当前脚本面向 Windows x64。每位开发者使用自己的 Steam 游戏文件，游戏和创意工坊依赖均不随仓库分发。

1. 在 Steam 安装游戏。当前验证基线为 public-beta v0.115.0，游戏提交号为 5b7e59a8。在创意工坊订阅 [BaseLib](https://steamcommunity.com/sharedfiles/filedetails/?id=3737335127)，验证版本为 3.4.10。
2. 准备 [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0) 和 [MegaDot 4.5.1-m.16 Windows C# 版](https://megadot.megacrit.com/)。项目以游戏的 net9.0 为目标，首次编译可能需要联网从 NuGet 获取引用包。
3. 复制 local.example.json 为 local.json。填写游戏根目录、包含 BaseLib.dll 的目录、MegaDot 可执行文件路径和包含 dotnet.exe 的 SDK 目录。JSON 路径可使用正斜线。local.json 已被 Git 忽略。使用独立缓存时可加入 cacheDir 字段。
4. 在仓库根目录运行下列命令。build.cmd 仅在本次构建进程使用 RemoteSigned，不改变系统执行策略。

~~~powershell
.\build.cmd -CodeOnly
.\build.cmd
~~~

第一条只编译，第二条会编译、导出资源并从导出的 PCK 回读中英文标签及场景入口。构建完成时查看 artifacts\compatibility.txt，核对游戏、依赖和包文件的 SHA-256。构建不会写入 Steam 目录。

## 工程结构

| 位置 | 用途 |
| --- | --- |
| SpireFrontier.sln、src | C# 工程及模组入口。使用本机的 sts2、GodotSharp、0Harmony 和 BaseLib 程序集 |
| assets/project.godot | 独立资源工程，使用 MegaDot 打开。只打包本项目的资源 |
| SpireFrontier.json | 模组清单。保留 affects_gameplay 为 true，让游戏检查联机双方的玩法模组 |
| scripts/check_pack.gd | 仅在开发时回读资源包，不随 Mod 发布 |
| artifacts/SpireFrontier | 构建成功后生成的同名 JSON、DLL、PCK 和 cards.csv |

如需在 IDE 中直接编译，先设置 STS2_GAME 和 STS2_BASELIB 环境变量，再打开解决方案。只使用 build.cmd 时不需要配置系统环境变量。


## 远征结构

- src/Entry.cs 在 NMainMenu 准备完毕后挂接 F8 入口，通过 ModStorage 读取卡牌表，写入本地独立存档。远征层挂在持续存在的 NGame 下，跨主菜单和房间切换保留网络连接。
- assets/SpireFrontier/demo/world.json 定义地图、邻接边、特殊目的地、敌人、掉率、居民、遗物和药水。节点编号从 0 开始，索引 0 是入场点。新增地图后在营地切换。遗物的四个数值按普通、稀有、传说、神话排列，以 null 禁用某档。native_encounters 把地图敌人 ID 对应到本机 EncounterModel 类名。新增独特机制时还需更新 expedition.gd 和原版模型映射。
- src/EngineSession.cs 将本机牌组和装备装入临时单人 RunState，加载原版 NRun、NCombatRoom 和 CombatManager。CombatWon 记录胜利，CombatEnded 或失败事件提交一次结果，延迟至本帧结束后清理并返回远征。退出重试使用快照。src/Isolation.cs 的 Harmony 补丁只在这个临时局内生效，用来隔离爬塔存档、教程、战后奖励和结局。
- src/Loadout.cs 绑定卡牌费用、动态变量、稀有度和升级、克隆，登记每瓶药水在随身列表的索引。共斗时由 src/Reinforcement.cs 在先进入者的战斗中逐席添加增援玩家，增援者通过 Steam 发送指令，详情见[增援实现](docs/reinforcement.md)。房主按战斗编号验收结果，各自的卡组、背包和生命独立。改动原版模型或变量名后要在游戏中复测。
- native.gd 将原版地图组件绑定到网状路线。普通事件和力量回响从本机游戏载入 events/default_event_layout 与 events/event_option_button，按 world.json 的 portrait 指定插画，为每个事件提供两个选项。文本、消耗、奖励和联机校验都由远征管理，不进入爬塔的多人投票流程。
- view.gd 管理营地、背包、操作与存档，camp.gd 在五幅场景中绑定建筑、人物、营火和圣所。camp_layout.gd 使用 1672 × 941 原画坐标记录物件轮廓、人物位置和先古之民的席位。hotspot.gd 控制物件高亮，camp_light.gdshader 与 shrine_light.gdshader 控制火光和水面反光。八个席位可以从本地 portraits 目录单独读取 PNG，文件名见试玩说明。atlas.gd 根据 routes.gd 的视野和自己的到访记录绘制可见节点与路径，悬停时显示与抽取共用的遭遇池。mist.gdshader 读取游戏本地的云雾纹理。平移和缩放写入本机存档，队友同步和移动都不改变视角。motion.gd 负责贴图按钮、粒子和动效，rarity.gd 绘制遗物光效。旧的独立预览和旧档中尚未结束的简化战斗沿用预览适配器。预览和游戏内的联机协议指纹互斥。
- routes.gd 生成共 397 个网状地点。种子决定林区边缘与疏密，cells 记录视野使用的逻辑坐标，surges 记录各点的额外强度。world.json 中 generator.places 以节点编号字符串为键指定少量固定地点。generator.weights 和 generator.biome_weights 分别定义普通密林和群落的节点权重，plain 留空，event 从地图 events 中抽取普通事件，echo 对应 generator.echoes 指定的角色事件，cache 生成材料。generator.biomes 每项带有配色、地名词根和弱敌、普通、精英、首领四类怪物池。cluster_size 给出每个连片群落的规模范围，biomes 数组中的 -1 代表普通密林。没有 generator 的地图沿用静态 nodes 和 edges。当前路线存在 s.layout，联机由房主同步，读档不会重建。
- wildlife.json 是 14 种原创敌人的数据源。moves 顺序循环，生命不高于 threshold 对应百分比时，下次选招转入 phase 并循环。配置 syncPhase 后，转阶段时保持相同的招式顺序，开场召唤不会重复。每招可以有 damage、hits、element、block、strength、dexterity 和 summon。修改后需要重建 DLL 和 PCK，联机各方都要更新。ForestLineup.cs 注册怪物与遭遇，ForestMonster.cs 创建原版状态机并控制意图和动作，ForestDamage.cs 标注原版中毒伤害、结算属性及临时敏捷。wild_actor.gd 的 BOX 为每个角色定义待机、出招、受击三张画面的像素范围。
- tests/wildlife.gd 检查 14 种敌人的 63 个招式、阶段切换、逐段破防及强敌预览。tests/forest_ui.gd 仅在测试局揭开整图，使用和 tests/field_ui.gd 相同的参数。测试构建的 wildtourimg0 在原生战斗中逐个加载并截图，wildcheck0、wildcheck10 检查逐段结算，wildboost0 验证双倍生命、格挡、伤害和敏捷恢复。host10wild 和 guest10wild 搭配，双方加 reverse 可互换增援方向。
- pack_view.gd 按随身物品顺序显示战利品与容量。expedition.gd 的 volume、occupied、fits 统一校验单件、批量、奖励和换牌的空间消耗。行囊和地面均以 mat/材料ID/数量 表示一叠。merge_material 优先填入未满的堆叠，再使用空余容量。单件支持部分收取。读档时移除旧格位和预先生成的遭遇，保留已开始的战斗和所有物品。
- world.json 的 materials 以稳定 ID 定义名称、图标 art、每叠上限 stack、营地库存字段 stock、搜刮概率 chance 和数量范围 amount。为兼容旧存档，石材、药草和精华继续对应 metal、herb、dust。新材料应使用独立的库存字段并提供图标。地图的 cache_bonus_percent 单独控制额外物品。工坊的升级费用见 expedition.gd 的 bench_cost，导师价格与声望门槛见 jobs.gd。
- maps.overgrowth.common_battle 定义普通奖励。trophies 按遭遇 ID 配置去重的材料列表。trophy_chances 按数量 0 至 4 设置权重，首领每项额外加一。材料中的 stock 是存档字段，不能和角色属性重名。
- world.json 的 monster_cards 以原版引擎注册的类名为键，damage、block、amount 按四档品质填写，recipe 按材料 ID 扣除。新增怪物牌需注册 CustomCardModel 和 Loadout.Models，并补充预览逻辑。撕咬的伤害加成由 FeralBite.ModifyDamageMultiplicative 按当前卡牌实例和目标类型判定。新牌暂时独立于用户 CSV。
- tests/beast.gd 覆盖普通掉落、强敌精华、配方缺料、撤离失败、专属材料、力量回响和重复到访。EngineProbe 用 toothimg11 驱动原版战斗与学习界面，host11tooth 和 guest11tooth 覆盖同点增援并各自取得牙齿。
- expedition.gd 处理规则、卡牌实例、掉落与结算。data/cards.csv 以 ID 和品质为复合主键。修改数值无需重新编译，游戏内重启前将表同步到 mods/SpireFrontier。不要用构建产物覆盖正在编辑的设计表。
- SteamExpedition.cs 复用游戏初始化的 Steamworks.NET、好友邀请与 P2P 连接，link.gd 处理入房校验和四人房间状态。房主处理远征输入，队员保有各自的营地。协议改变时更新 PROTOCOL。

- Wayfarer.cs 定义两张独立的 BaseLib 卡牌，禁止加入原版卡池。打击、防御使用独立 CSV ID，绑定到游戏本身的打击、防御模型。地图强度通过整百分数传入原版引擎，只有当前远征的敌人参与缩放。
- 卡牌标识由基础 ID、冒号与品质序号构成。可选的 ~i 表示初始赠牌，~数字表示剩余耐久，@数字标记出发时的快照下标，末尾 + 表示升级。归火由每张实例单独判定，~i 默认附带归火，后附的归火写在品质和耐久之间，例如 PommelStrike:0!hearth~4@2+。使用 simple、plain、uses、has_keyword 读取标识。
- 工作台或事件可在本地权威结算中调用 grant_keyword(zone, index, HEARTH)。zone 可为 deck、stash 或 bag，返回 true 时才扣费和保存。重复附加返回 false。联机时由房主结算，未开放无成本的客户端命令。tests/hearth.gd 验证同名牌、换牌、背包、低血量移动、升级和私人仓库。测试驱动 hearth13img 还会核验原版关键字、提示和阵亡回执。
- world.json 的 reward_weights 按精华、药水、遗物顺序设置。mythic_per_10000 控制每个卡牌候选的神话几率。generator.biomes 定义群落专属候选。首领只由各群落的 boss 池产生。同一列表中重复 ID 表示权重。sight 指定可见圈数。普通区域按 pools 抽取。art 目录只包含本项目的原创插画。

## 测试与协作

Windows PowerShell 在仓库根目录运行以下命令。首次使用先按上文准备 local.json。独立预览需本机 Steam 版游戏资源，预览绑定的本机路径只写到被忽略的 artifacts 目录。

~~~powershell
.\build.cmd
.\preview.ps1 -Check
.\preview.ps1
~~~

- 终章独立试炼在完整构建后运行 `.\scripts\Start-FinaleDev.ps1`。加 `-Fight 9` 可直达万船灯母的开场，`-Fight 16` 直达建筑师。[终章测试范围](docs/finale/README.md#测试范围)列出剧情、部位选择、战斗和模拟联机各自的验证方式。
- tests/field.gd 生成并检查 512 局地图，验证视野、容量、读档迁移和用药。tests/fog.gd 验证 32 种遭遇映射、240 场进入与重复结算、12000 次群落概率抽样。tests/field_ui.gd 使用和 tests/ui.gd 相同的四个参数，通过鼠标输入测试总览四个入口、工坊、营火、八个先古之民席位、单张立绘替换、雾中命中、怪物池、拾取和视角保持。三项测试终行均应包含 failures=0。
- tests/materials.gd 验证事件选择与恢复、空地、搜刮抽样、部分合堆、超重、旧档和新增材料入库。
- tests/wayfarer.gd 验证旧档、赠牌、换牌、耐久、修复及战利品抽样。EngineProbe 的 way 用例检查两种新牌的实际效果、禁用关键字和敌方倍率。
- tests/independent.gd 验证各自战斗、经过同一地点、票据去重、用药、死亡、断线和恢复。使用 MegaDot 的 --headless --path assets --script 参数指定测试脚本绝对路径，随后用 -- 传入 data/cards.csv 绝对路径。
- tests/EngineProbe.cs 只在显式传入 -p:FrontierTest=true 时编入 DLL。测试实例需要配置独立的 Godot 用户目录 SpireFrontier-Engine-Smoke-030 和 SpireFrontier-Engine-Smoke-030-b，禁用 Steam，在隔离的副本目录启动本机游戏。--sf-check=case 测两次连续战斗，audit 检查卡表与模型，repeat 测同一节点三次原版战斗和战后视角，pause 测首领战保存重试和放弃，screen 测真实渲染，field 在隔离目录拍摄营地、地图和背包截图。fieldcamp 检查五区、名称、八席以及工坊点选，fieldcampwatch 通过测试环境变量 SF_TEST_WATCHER_PCK 挂载观者资源包，验证可选席位场景。这两项需要渲染。先后启动 host、guest 可在回环端口 38873 测试同点增援。双方添加相同后缀 reverse、early、drop 或 show，分别验证反向增援与选牌、提前结束、断线或鼠标操作。show 需要渲染。测试牌组固定以便重复验证。请使用常规 build.cmd 生成分发包。
- tests/rules.gd 验证出发、结算、寻访、升级、好勇斗狠、价格和卡牌执行路径。tests/pair.gd 用两个 MegaDot 进程跑 TCP 回环测试，端口 38853。tests/ui.gd 以真实场景测试按钮、鼠标点选、选牌、工作台和撤离。测试目录及本地扩展描述不会进入交付包。
- 游戏内测试时将 artifacts/SpireFrontier 完整目录放入游戏 mods 下。启动日志中应出现 [SpireFrontier] Menu attached。主菜单按 F8。联机请采用相同构建和卡牌表。
- 使用本地 Git 功能分支协作，只提交源码、文档、数据和测试。游戏程序集、资源、缓存、个人配置与存档均不提交。

## 卡牌文本和探索记录

- CardText.cs 和战斗共用 Loadout.Configure，将 CSV 中对应品质、升级状态的数值写入临时卡牌实例，再请求原版牌库描述。native.gd 保留原版文本控件以渲染词条和图标。纯文本提示单独清理格式标签。每次 setup 都清空缓存。独立预览程序未加载原版程序集时使用简化描述。
- GIFT_TIER 决定各赠牌的初始档位。~i 赠牌同样占用品质名额。profile.gd 验证开局属性和旧档升级，text14bimg 测试读取全部卡面并在内存里修改 CSV 验证数值更新。
- 地图用 charted 保存曾经看到的静态节点编号，visited 单独记录实际到访。当前视野由 Route.sight 计算，动态对象可单独放入 s.roaming，每项包含 node 和 name。地图图标和悬停信息都通过 visible_roamers 筛选。请勿把移动实体写进静态节点。tests/fog.gd 测试地图记忆、读档、分路、移动事件和敌人的可见性。

## 居民、委托与援军

- jobs.gd 定义发放人、委托、所需材料、专属遗物和导师牌池。新增导师时应让 MENTORS 的值匹配 CSV 来源。声望、物资委托和主线进度分别由 rep、errands、quest 保存。测试见 tests/quest.gd。
- routes.gd 在常规节点中选取三个相连地点作为强盗营地。地图上的额外任务标记不会写入 charted。初次进入旧远征保留原路线。任务阶段依次为 search、talk、return、done。
- src/Escort.cs 为剧情队友分配独立编号，每个角色单独驱动。仅目标战会设置 escort，读取原版角色与卡牌模型。驱动器在原版出牌阶段依次提交出牌和结束回合动作，退出时解除订阅。quest 测试核对两回合弃牌，questnatural 用初始牌组和火焰药水实战，hostraiders、guestraiders 验证双人同场。
- native.gd 的 rewards 使用游戏本机奖励窗口和按钮场景，移除依赖原版局的逻辑脚本，接入远征结算。背包规则、物品序号和操作校验仍归 expedition.gd 管理。

## 0.16.0 营地与卡牌

- jobs.gd 的 INVITES 记录寻访任务、节点类型和交付材料。invite 和 clue 是个人进度。任务簿复用地图已有地点。力量回响独立提供三选一奖励。
- expedition.gd 的 fuse 使用区域和下标区分每张实体牌，主牌查表换档，材料牌按下标倒序移除。原版战斗与营地按同一套品质数据绘制神话牌。
- relics、potions 记录随身装备，vault、bottles 记录留在营地的储备。tests/progression.gd 检查入营、学习、升级、遗物上限和升阶。联机协议 sf25-3-field 需要所有端同步升级。

## 0.17.0 密林遭遇与事件

- generator.weak_bias.center 按圈数索引，edge 按相邻六格中非同群落的格数索引。普通战斗取两者的最大值作为改抽本地弱敌的百分比。fringe 在生成布局时计算，旧布局读档时补算。encounter_pool 同时驱动进场抽取与预览，encounter_rates 合并重复权重。
- 旧存档的 surges 仍保存原始抽样值，surge 统一折半。远征与原版引擎两端分别限制 200%。reserved_encounters 按原版章节保留本次移出的六类编组，仅用于续接尚未结束的旧战斗。
- tests/EngineProbe.cs 的 vantom17img 从墨灵沼泽实际首领的相邻点进入原版战斗，校验生命与回合、胜利回执。wildboost0 验证上限处的倍率和风属性。story17finalimg 在原版引擎内验证两个事件按钮、灰色禁用、地图返回和暂停菜单略过。房主和客机统一使用 sf17-1。

## 0.18.0 元素力量

- [密林配方](docs/elemental-crafting.md)列出 14 张元素怪物牌、专属掉落及升阶费用。element_cards.json 既作为游戏资源又嵌入程序集，修改后要重新打包。ElementCard、EssencePowers 与 ForestDamage 处理原版战斗。增援者只发送操作，由先进入战斗的一端结算。
- world.json 下 craft.relic、craft.potion 为基础费用，craft.values 按四种品质记录药效。药水普通版沿用旧 ID，其余带品质后缀。Loadout 仅在创建的本局药水副本上设置数值。
- tests/essence.gd 枚举全部 100 个概率区间，检查 2 万次首领材料抽取、配方原子扣费、品质、存档和装备。EngineProbe 的 essence0tourimg 从冠鹿庭开始依次验证敌群、元素伤害与状态。host18outfitelement 和 guest18outfitelement 验证双人混编增援。当前协议 sf25-3-field。

## 0.19.0 双人远征

- 正式包只使用 Steam 好友与 SteamNetworkingSockets。房主选中好友后发送 InviteUserToGame，受邀端通过 GameRichPresenceJoinRequested_t 或启动参数接收，在主菜单或营地自动连接，准备由队员确认。仅允许邀请目标的 Steam 身份，握手验证临时凭据、协议和内容摘要。勿把握手凭据写入日志。
- CombatReplica.cs 在本机原版战斗里显示另一端的战况。增援端不执行远端战斗动作，不保存临时运行局或生成结算。详情见[同点增援](docs/reinforcement.md)。
- tests/materials.gd 检查旧档和 1 点生命下的 200 次连续移动，tests/essence.gd 覆盖所有怪物牌。测试引擎中用 rank19img 依次点选撕咬各档，使用 host19reverseimg 与 guest19reverseimg 验证反向增援和选牌。host19chainelement 与 guest19chainelement 检查同步牌堆、能量、生命、药水与连续两个共同回合。使用 latedrop 后缀测试入场后掉线。host19chaindragguardelement 与 guest19chaindragguardelementimg 用原版房间检查逐段伤害、格挡、中毒和鼠标拖牌。测试光标只在测试程序集的模拟拖动期间生效。双进程测试使用仅测试编译可用的本地回环适配器。

## 0.20.0 四人远征与战斗特效

- 房间最多四名真人。地图房主转发战斗请求和各自的输入，任何人均可先开战。每场战斗按座位管理最多三名真人援军。六个增援席位由真人援军和剧情伙伴共享。参见[同点增援](docs/reinforcement.md)。
- src/CombatVisuals.cs 记录原版表现事件，按本地允许的特效类型重放。src/CombatReplica.cs 依次关联角色、更新状态、重放特效，最后移除已死亡的目标。
- tests/party.gd 检查四人分路、组队和个人结算，tests/relay.gd 覆盖压缩消息、识别错误数据和分发。FrontierTest 下依次启动 host、guest、guestb、guestc，加同一个 quad 后缀，使用本地端口 38873 至 38875。relay 由第二位玩家开战，sixseat 加三个自动伙伴并检查超限，latejoin 分批加入，gone 让最后一名队友掉线。双端 tourfx 后缀可以检查多个图层的原版特效。测试用模拟传输与截图逻辑不进入正式包。

## 0.20.1 职业牌分档

- 90 张战士牌与 91 张猎人牌按各自原版品质定标。基础与白卡对应普通，蓝卡对应稀有，金卡对应传说，先古对应神话。普通打击、防御的职业版与游荡者各自独立。
- src/TierEffects.cs 仅对远征登记的卡牌生效。愤怒、全身撞击读取段数，全身撞击还把伤害列加到每段格挡伤害上。好勇斗狠和破灭读取特效值作为张数，破灭填 0 时沿用原版一张。倾泻、萎靡沿用原版 X 费结算。巨像读取特效值的百分数，0 保留原版 50%，叠加时采用较高的减伤。绯红披风读取失血列。
- 测试包中 audit21tiers5 检查全部品质和升级值。tierplay21 检查双段、减伤、取回和回合失血。tierplay21top 检查翻牌、X 费和施毒。正式包不包含测试代码。联机协议 sf25-3-field 会携带特殊牌面参数和巨像、绯红披风的状态值。

## 0.20.2 固定品质的职业牌

以下 13 张牌只保留原版品质，仍可按原版规则升级为「+」，无法用三张同名牌升阶。

- 稀有（6 张）　恶魔护盾、地狱之刃、杂耍、计算下注、无尽刀刃、蜃景
- 传说（6 张）　倾泻、黑暗之拥、主宰、地狱狂徒、原始力量、萎靡
- 神话（1 张）　腐化

旧存档载入时，其他品质的副本逐张转回原版品质，保留张数、升级、耐久和归火。如果转换后超过地图的高品质卡携带上限，出发前可在营地调整牌组。恶魔护盾仍受联机专属牌的学习限制。联机时所有人都要更新完整模组。

- 职业牌 685 行，游荡者起始牌 16 行。expedition.gd 的 ORIGINAL_ONLY 控制品质校验、存档转换及升阶。tests/original_only.gd 检查旧副本、学习、奖励与升阶。战斗中生成的临时牌在增援端按原版品质显示。

## 0.21.0 远征与营火

玩法与数值见 [试玩说明](PLAYTEST.md)。tests/campfire.gd 检查不同品质的耐久、跨堆扣费、离开与读档、换装和撤离。tests/atlas_ui.gd 检查材料对照、遗物升阶、营火修理、区块画面与未发现敌人遮蔽。联机协议 sf25-3-field 的火堆修复参数包含区域与下标，服务端重新计算材料、位置、次数及卡牌状态。会话临时角色的图鉴按席位结算，接收方合并本地已有记录。

## 0.22.0 开局教学与同名遗物

新档完成序章后接取捏奥的委托。出战牌组为 22 张，额外 6 组普通打击和防御存入仓库。tests/intro.gd 使用模拟存档回调和真实鼠标事件，检查接取、升阶、跳过、读档、重看、返回营地、短按取消、备份失败和长按重开。游戏内备份文件为 camp-before-reset.json。

tests/duplicates.gd 检查同名遗物的升阶、联机准备、换装、撤离和阵亡。每件遗物占一个栏位，原版战斗按 ID 汇总数值。EngineProbe 的 way 测试验证叠加格挡、升级后的神话秘药与猛击。协议 sf25-3-field 要求所有玩家更新到同一版。

## 0.23.0 初潮

- 首次打开尚未接受委托的模组档案时，prologue.gd 启动单人临时战斗。FirstTide.cs 使用原版死亡拦截和治疗流程。首条生命 35 点，复生时当前生命和上限都为 9,999。归潮按玩家生命上限与当前格挡之和造成一次攻击。
- first_tide 只标记已抵达圣所的剧情进度。正常接取任务后沿用既有升阶教学。重温不改动角色档案。旧档与存档中的人物标识保持不变。
- 圣所席位和对话大图读取 art/ancients 中由玩家提供的八张 PNG。文件名与本机自定义目录的约定相同。联机不传输图片。
- tests/prologue.gd 检查重试、过期结果、读档、重温和清档。tests/field_ui.gd 检查所有席位与对话大图。EngineProbe 中以 tide 开头的测试通过原版动作队列出牌，后缀 img 截图，retry 检查提前阵亡，quitreplay 检查中途退出与重温。

## 0.24.0 群落遗物与战斗地图

- [密林群落遗物](docs/biome-relics.md)列出六个事件、十八件主动遗物与各阶数值。active_relics.json 同时打进 PCK 和程序集，修改任意数值后需同时更新两者。relic_ui.gd 负责战斗栏和熔铸台，BiomeRelic.cs 在战斗发起者的动作队列上按玩家与装备位结算。
- tests/relics.gd 检查分布、各阶熔铸和失败回执。tests/field_ui.gd 覆盖未入营时的空场景、单人入营和全员入营。tests/EngineProbe.cs 的 gear 与 gearwind 场景验证原版地图按钮、仓库和背包动画、主动遗物及重复触发保护。quad 配合 gear 测试增援者各自的次数与同步。
- 战斗地图复用远征地图的只读模式，序章无远征地图。模组使用原版 NCardTrailVfx 跟随营地卡面。需要主动遗物或多人增援时，该场临时战斗关闭原版回放写入，原版爬塔流程不受影响。

## 0.24.1 群落遗物充能

- active_relics.json 中标注 recharge 的七件遗物使用独立充能。存档沿用 id:tier 表示初始 2 点，其余状态为 id:tier:units。每 2 个单位为 1 点，奇数表示已参战 1 场，最多 6 个单位。换装原样保留，熔铸仅按种类和品阶分组。
- 战斗发起端按席位和装备位记录已发动次数，增援快照与结算用 relicUses 传回。胜利结算先扣除消耗，再为参战装备各增加 1 个单位。详见[同点增援](docs/reinforcement.md)。
- tests/charges.gd 检查四个品阶、充能上限、同名副本、读档、换装、熔铸和错误回执。EngineProbe 的 gearcycle 检查跨三场连用、耗尽和恢复，quad 配合 gear 检查不同席位独立消耗。

## 0.25.0 密林手记

- [密林上篇](docs/forest-journal.md)列出任务、物资、声望、台词和六件先古遗物的配方。长期规划为每位 NPC 25–30 级，本次只开放涅奥与铁甲战士的前 12 级。叙事和委托配置在 forest_stories.json，chronicle.gd 处理结算，forest_menu.gd 负责面板，jobs.gd 管理逐级授课。
- sf25-3-field 交换已接剧情、证物、两位发放人的声望及出发配置。宾客侧保存个人委托、仓库和随机列表。主机按实际参战玩家逐个判断战斗目标，安全撤离时才确认带回证物。
- tests/forest.gd 覆盖 14 节剧情、24 份普通委托、50 个地图种子、声望、身份校验、材料、安全箱及六件先古遗物。tests/chronicle_ui.gd 走真实按钮。EngineProbe 的 oath 测试检查精英战首回合手牌、能量、力量和格挡。

## 0.25.1 卡牌升级与交谈

- 刻印台升级与初始赠牌标记分开。expedition.gd 的 UPGRADE_COSTS 同时供升级按钮、台面价目和扣费使用。主牌升阶保留「+」，按当前品阶读取升级数值。
- upgrade_reveal.gd 复用已安装游戏的卡面和升级粒子。实体护符按实际牌组变化显示，赐福按房主确认的出发槽位显示。渲染层不参与结算。
- 交谈入口在 forest_menu.gd。tests/upgrade.gd 验证四档费用、缺料、初始赠牌和先后顺序。tests/chronicle_ui.gd 检查弹出卡面、跳过、重复同步、刻印台及对话入口。

## 0.25.2 共享搜刮与工坊

- 联机搜刮由房主结算。同点玩家共享剩余条目，拾取和放回都会更新相关玩家的序号。旧序号不能取走已换位的物品。最后一人离开后，claimed 阻止再次生成。tests/party.gd 覆盖四席并发与离线交接，tests/pair.gd 追加 shared 参数可运行两进程共同搜刮。
- 蓝图以 plan/类别/成品标识保存。plans 记录待研习和重复的实物，recipes 是个人已掌握的配方。known_materials 记录已获得的材料。工坊等级在原有五项后追加兽印台和修复台。tests/blueprints.gd 检查迁移、库存、研习、升阶、安全箱和收购。
- [密林配方](docs/elemental-crafting.md)列出六个群落的搜刮池、蓝图概率和工坊费用。[试玩说明](PLAYTEST.md)收录风系招式和多人搜刮规则。

## 0.25.3 远征队与搜刮入口

- SteamExpedition 在 Steam 初始化后监听邀请，主菜单就绪后再交给营地。邀请按席位绑定好友。收不到回调时可用同一邀请手动连接。日志标记为 [SpireFrontier][Party]，不输出邀请凭据、账号和存档。
- party_ui.gd 分开显示 Steam 在线、待入队、已入队、准备和地图同步。准备消息与队长回执按序号对应。所有队员都通过检查后才能出发。每个客机应用地图后独立回执。心跳停滞 12 秒后显示连接不稳，继续超时则断开。
- tests/lobby_ui.gd 用两份界面验证自动入队、备用邀请、准备与取消、失联、过期、数据不符及同步进图。tests/field_ui.gd 检查节点上的搜刮按钮、平移跟随和反复打开。

- 营地最多装备 10 件，其中传说最多 4 件，神话最多 3 件，先古赐福独立结算。野外没有装备件数上限。增援快照用按槽位排序的已锁定下标列表，消耗数组按参战装备数扩展，兼容旧存档中长度为 10 的回执。地图和战斗可滚动查看多余装备。撤离时第 11 件起按顺序入库。
- 炼金釜允许将仓库材料转成能量。tests/cauldron.gd 覆盖各等级的耗材与产量、越界输入、81 件遗物读档和撤离。EngineProbe 的 oathwide 和 quadgearwide 场景验证高位充能独立性。

### 构装体工厂与先古遗迹验证

使用独立测试目录和同一份资源包快照运行 tests/foundry.gd 与 tests/foundry_ui.gd，分别验证地图、条件战利品、手动研习、跨图配方和模型姿态。原版引擎测试构建支持 foundrytourbatch0、10、20、30、40、50、60 各起点，覆盖 68 种遭遇。用 hostfactoryduo 和 guestfactoryduo 验证第二回合增援、引雷针、属性意图、出牌及共同结算。测试构建仅用于隔离的本地客户端。
