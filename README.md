# SpireFrontier

《杀戮尖塔 2》合作探索 Mod 的开发工程，名称暂定。目标是保留原版节点地图的表现，允许队伍在地点间自由移动、折返并升级起始基地。

目前的 v0.1.0 只检查加载入口、地图与联机接口和资源包，不会修改地图、战斗、存档或基地数据。这个版本用于搭建和验证开发环境。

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

第一条只编译，第二条会编译、导出资源并从导出的 PCK 回读中英文标签。构建完成时查看 artifacts\compatibility.txt，核对游戏、依赖和包文件的 SHA-256。构建不会写入 Steam 目录。

## 工程结构

| 位置 | 用途 |
| --- | --- |
| SpireFrontier.sln、src | C# 工程及模组入口。使用本机的 sts2、GodotSharp、0Harmony 和 BaseLib 程序集 |
| assets/project.godot | 独立资源工程，使用 MegaDot 打开。只打包本项目的资源 |
| SpireFrontier.json | 模组清单。保留 affects_gameplay 为 true，让游戏检查联机双方的玩法模组 |
| scripts/check_pack.gd | 仅在开发时回读资源包，不随 Mod 发布 |
| artifacts/SpireFrontier | 构建成功后生成的同名 JSON、DLL 和 PCK 文件 |

如需在 IDE 中直接编译，先设置 STS2_GAME 和 STS2_BASELIB 环境变量，再打开解决方案。只使用 build.cmd 时不需要配置系统环境变量。

## 协作及测试

- 从 main 建立功能分支。每次提交前运行完整构建，检查 git status，勿提交游戏程序集、拆出的素材、本地配置或个人存档。
- 手动测试前先退出游戏。将完整的 artifacts\SpireFrontier 目录放在游戏安装目录的 mods 下，避免保留多份同名模组。在游戏的模组设置中确认加载状态，检查日志中标签是否为 True。此步骤会让游戏加载开发版，日常游玩可先移出该目录。
- 联机时双方使用同一游戏版本、BaseLib 和同一份构建产物，并核对影响玩法的其他模组。朋友只参与游玩时不需要 SDK 或编辑器。
- 后续测试至少覆盖两人选点分歧、反复往返、基地升级的重复扣费、切换房间、存读档和掉线重连。以上项目还没有实机验证。

## 地图与联机设计笔记

- 地图视图可从 NMapScreen 入手，图结构使用 ActMap 和 MapCoord。当前版本 RunState.AddVisitedMapCoord 对已经记录过的坐标会返回 false。自由折返需要区分探索记录、队伍当前位置和本次访问的房间。
- 优先验证 MapSelectionSynchronizer 的选点投票流程，以及 ActionQueueSynchronizer 的同步动作流程。基地升级需要同步资源花费与等级变更。队伍是否能分开走、基地是否跨局继承都还没有定案。
- 复用原版美术时从玩家自己的游戏安装中引用。不要把游戏的原始资源放入 Git 或打包分发。

[社区 Mod 开发文档](https://github.com/Alchyr/ModTemplate-StS2/wiki) · [创意工坊发布规则](https://megacrit.com/sts2-mod-rules/)
