# SpireFrontier 雾境远征

双人可分路的搜打撤原型，当前为 v0.5.0。游戏内使用独立的原版战斗。启动、联机和限制详见 [试玩说明](PLAYTEST.md)。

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
- src/Loadout.cs 绑定卡牌费用、动态变量、稀有度和升级、克隆，登记每瓶药水对应的背包格。战斗中不通过 TCP 发送出牌或结束回合。房主按战斗编号验收结果，双方的卡组、背包和生命独立。改动原版模型或变量名后要在游戏中复测。
- native.gd 将原版地图组件绑定到网状路线。view.gd 管理营地、背包、操作与存档，camp.gd 组合原版休息地、旅人席位和圣所，hotspot.gd 用多边形命中检测响应两张营地插画上的建筑和人物。atlas.gd 绘制可缩放的群落与路径，并在悬停时加载本机怪物场景。motion.gd 负责贴图按钮、粒子和动效，rarity.gd 绘制遗物光效。旧的独立预览和旧档中尚未结束的简化战斗沿用预览适配器。预览和游戏内的联机协议指纹互斥。
- routes.gd 生成十一圈共 397 个网状地点。world.json 中 generator.places 定义地点，保留 0、1、2、3、5、8、12、13、36 的入口、教学路线及首领与撤离点用途。没有 generator 的地图沿用静态 nodes 和 edges。当前路线存在 s.layout，联机由房主同步，读档不会重建。
- pack.gd 校验物品占格、重叠和旋转。pack_view.gd 响应拖放和物品预览。s.slots 按物品索引记录单元格序号乘二加旋转位，移动不改变原版战斗中的药水索引。联机的 pack 和 stow 操作传递物品索引乘一千加位置编码，由房主重新校验。
- expedition.gd 处理规则、卡牌实例、掉落与结算。data/cards.csv 以 ID 和品质为复合主键。修改数值无需重新编译，游戏内重启前将表同步到 mods/SpireFrontier。不要用构建产物覆盖正在编辑的设计表。
- link.gd 实现双人局域网直连和版本校验，房主处理远征输入，双方保有各自的营地。联机房间码只用于可信网络上的入房确认。协议改变时更新 PROTOCOL。

- Wayfarer.cs 定义两张独立的 BaseLib 卡牌，禁止加入原版卡池。打击、防御使用独立 CSV ID，绑定到游戏本身的打击、防御模型。地图强度通过整百分数传入原版引擎，只有当前远征的敌人参与缩放。
- 卡牌标识由基础 ID、冒号与品质序号构成。可选的 ~i 表示初始赠牌，~数字表示剩余耐久，@数字标记出发时的快照下标，末尾 + 表示升级。出发牌换下后仍受死亡保护。使用 simple、plain、uses 读取标识，避免直接把实例字符串当作设计表主键。
- world.json 的 reward_weights 按选牌、药水、遗物顺序设置。mythic_per_10000 控制每个候选的神话几率。generator.biomes 定义三类群落的分池，incursion 为改抽其他群落的百分比。preview_groups 映射到本机怪物立绘。art 目录只包含本项目的原创插画。

## 测试与协作

Windows PowerShell 在仓库根目录运行以下命令。首次使用先按上文准备 local.json。独立预览需本机 Steam 版游戏资源，预览绑定的本机路径只写到被忽略的 artifacts 目录。

~~~powershell
.\build.cmd
.\preview.ps1 -Check
.\preview.ps1
~~~

- tests/field.gd 生成并检查 512 局地图，验证背包、读档迁移和用药。tests/field_ui.gd 使用和 tests/ui.gd 相同的四个参数，通过鼠标输入测试建筑、物品拖放、冲突与旋转，并保存截图。两项测试终行均应包含 failures=0。
- tests/wayfarer.gd 验证旧档、赠牌、换牌、耐久、修复及战利品抽样。EngineProbe 的 way 用例检查两种新牌的实际效果、禁用关键字和敌方倍率。
- tests/independent.gd 验证各自战斗、经过同一地点、票据去重、用药、死亡、断线和恢复。使用 MegaDot 的 --headless --path assets --script 参数指定测试脚本绝对路径，随后用 -- 传入 data/cards.csv 绝对路径。
- tests/EngineProbe.cs 只在显式传入 -p:FrontierTest=true 时编入 DLL。测试实例需要配置独立的 Godot 用户目录 SpireFrontier-Engine-Smoke-030 和 SpireFrontier-Engine-Smoke-030-b，禁用 Steam，在隔离的副本目录启动本机游戏。--sf-check=case 测两次连续战斗，audit 检查卡表与模型，pause 测首领战保存重试和放弃，screen 测真实渲染，field 在隔离目录拍摄营地、地图和背包截图。先后启动 host、guest 可在回环端口 38873 测试独立战斗。测试牌组固定以便重复验证。请使用常规 build.cmd 生成分发包。
- tests/rules.gd 验证出发、结算、救援、升级、好勇斗狠、价格和卡牌执行路径。tests/pair.gd 用两个 MegaDot 进程跑 TCP 回环测试，端口 38853。tests/ui.gd 以真实场景测试按钮、鼠标点选、选牌、工作台和撤离。测试目录及本地扩展描述不会进入交付包。
- 游戏内测试时将 artifacts/SpireFrontier 完整目录放入游戏 mods 下。启动日志中应出现 [SpireFrontier] Menu attached。主菜单按 F8。联机请采用相同构建和卡牌表。
- 使用本地 Git 功能分支协作，只提交源码、数据和测试。游戏程序集、资源、缓存、个人配置与存档均不提交。
