# SpireFrontier 雾境远征

双人可分路的搜打撤原型，当前为 v0.2.0。启动、联机和限制详见 [试玩说明](PLAYTEST.md)。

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

- src/Entry.cs 在 NMainMenu 准备完毕后挂接 F8 入口，通过 ModStorage 读取卡牌表，写入本地独立存档。
- assets/SpireFrontier/demo/world.json 定义地图、邻接边、特殊目的地、敌人、掉率、居民、遗物和药水。节点编号从 0 开始，索引 0 是入场点。新增地图后在营地切换。遗物的四个数值按普通、稀有、传说、神话排列，以 null 禁用某档。新增独特机制还需在 expedition.gd 接线。
- native.gd 在本机加载原版 PackedScene，只在新实例进入场景树之前移除常规爬塔脚本并绑定远征操作，不替换其他实例或共享资源。战斗场景保留原版组件树与角色骨骼，房间状态独立。view.gd 管理营地、背包、操作与存档，landscape.gd 绘制营地，rarity.gd 绘制遗物光效。
- expedition.gd 处理规则、卡牌实例、掉落与结算。data/cards.csv 以 ID 和品质为复合主键。修改数值无需重新编译，游戏内重启前将表同步到 mods/SpireFrontier。不要用构建产物覆盖正在编辑的设计表。
- link.gd 实现双人局域网直连和版本校验，房主处理远征输入，双方保有各自的营地。联机房间码只用于可信网络上的入房确认。协议改变时更新 PROTOCOL。

## 测试与协作

Windows PowerShell 在仓库根目录运行以下命令。首次使用先按上文准备 local.json。独立预览需本机 Steam 版游戏资源，预览绑定的本机路径只写到被忽略的 artifacts 目录。

~~~powershell
.\build.cmd
.\preview.ps1 -Check
.\preview.ps1
~~~

- tests/rules.gd 验证出发、结算、救援、升级、好勇斗狠、价格和卡牌执行路径。tests/pair.gd 用两个 MegaDot 进程跑 TCP 回环测试，端口 38853。tests/ui.gd 以真实场景测试按钮、鼠标点选、选牌、工作台和撤离。测试目录及本地扩展描述不会进入交付包。
- 游戏内测试时将 artifacts/SpireFrontier 完整目录放入游戏 mods 下。启动日志中应出现 [SpireFrontier] Menu attached。主菜单按 F8。联机请采用相同构建和卡牌表。
- 使用本地 Git 功能分支协作，只提交源码、数据和测试。游戏程序集、资源、缓存、个人配置与存档均不提交。
