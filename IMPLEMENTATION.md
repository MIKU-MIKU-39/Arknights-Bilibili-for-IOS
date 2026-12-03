# 实施与适配记录

<!-- Created by Xuyiming -->

2026 年 12 月 2 日，使用 Swift 项目 [BiliArknights-IPA-Patcher v1.1.0](https://github.com/MiohalationM/BiliArknights-IPA-Patcher/tree/v1.1.0) 的本地修改与 build 76 的 SDK 载体，生成了 2.8.01 / build 84 修复版未签名 IPA。用户安装测试后反馈“没问题”，没有逐项说明具体验证范围。自动匹配、包结构和完整性检查通过。

本次修改基于上游 Swift 项目 v1.1.0。原作者的 Python 打包器 v7.5.1 按版本配置选择打包引擎，支持到 2.7.91 / build 76。作者此后发布的 v7.6 已提供针对 2.8.01 的另一套自动适配实现。[原作者 v7.6 发布](https://github.com/lazhire/Arknights-Bilibili-for-IOS/releases/tag/v2.8.01)

## 现象与原因

Swift 工具的自动解析器原先将 IL2CPP 类型定义表固定按每条 88 字节读取。两个 iOS 样本中，模块表声明的类型数量与类型定义表长度相除，得到每条 92 字节。

| 样本 | 模块 | 类型 | 类型定义表大小 |
| --- | ---: | ---: | ---: |
| 2.7.91 / build 76 | 90 | 50,732 | 4,667,344 字节 |
| 2.8.01 / build 84 | 91 | 51,209 | 4,711,228 字节 |

对两份样本交叉核验，类型名称及 TypeDef 标记均与 92 字节步进一致。根据类型记录中的方法范围逐项检查，build 76 的 309,043 条和 build 84 的 312,285 条方法均指向对应类型。两个样本的非空字段范围也均落在字段表内。每条记录多出的 4 字节的具体含义尚未确定。

## 工具修改

修改 `Packages/IPAPatcherCore/Sources/IPAPatcherCore/HostIdentification/IL2CPPAutoResolver.swift`，先读取模块声明的类型数量，再根据类型表长度核定记录大小。保留 88 字节记录读取，增加版本 29 下的 92 字节布局。该布局中方法和字段数量的读取位置比原布局后移 4 字节，起始索引的位置保持一致。其余适配继续采用工具原有的匹配和字节级检查。

相关测试位于 `Packages/IPAPatcherCore/Tests/IPAPatcherCoreTests/IL2CPPAndOptionsTests.swift`。修正版的该测试组共 10 项通过，其中包括 88 与 92 字节布局的合成样本。

### 登录组件惰性初始化

首版测试包提示游戏登录组件尚未就绪。诊断显示 SDK 载体已加载，但 SDK 成员尚未初始化。检查 build 84 的字段布局和 getter 后，确认游戏在首次调用 getter 时才初始化该成员。旧桥接逻辑在调用 getter 之前要求该成员非空，导致无法到达初始化步骤。

修复版先检查 SDK 单例及外部工具依赖，调用原 getter，再校验返回对象类型及成员状态。自动解析器新增字段身份和偏移校验，周期性状态探针仍只读。修正后桥接核心测试和 10 项 Swift 定向测试通过。

本仓库的 [build84-swift.patch](build84-swift.patch) 记录相对于 Swift 项目 v1.1.0 的源码改动，可供审阅与移植。应用补丁后即可将这些修改加入上游工具源码。

### 12 月 3 日的运行时字段适配

`sdkMetaFieldOffset` 保存自动解析器确认的 SDK 成员偏移，桥接层从运行时配置读取它。旧配置没有这一字段时，默认使用旧版的 `0xc0`；显式提供时验证数值范围和对齐。自动适配还校验 `SDKExternalTools.s_instance` 的静态字段偏移为 `0x10`，以及 `Networker.m_overrideNetworkConfigs` 的实例字段偏移为 `0x48`。这些仍被桥接层按固定位置读取，校验失败时自动适配不能确认兼容。

本次修改后的 Swift 定向测试共 10 项通过。此次用于真实数据对照的 build 84 样本已是修补包，没有使用原始 IPA 重新打包，也没有对 12 月 3 日的新工具修改做真机验证。此前用户反馈“没问题”对应 12 月 2 日的修复包。后续游戏版本可能改变字段、SDK 或运行时布局，仍需逐版本验证。

## 重建与打包

以下命令以已检出上游 Swift 项目 v1.1.0 的目录为工作目录，先将本仓库的补丁应用到该源码。构建需要 macOS、Xcode、Swift 及[原作者 v7.5.1 发布包](https://github.com/lazhire/Arknights-Bilibili-for-IOS/releases/tag/bat)中的未修改 build 76 kit，需自行准备其中的 `manifest.json` 与 `payload.zip`。运行桥接测试并重建 kit 后，检查生成的清单 SHA-256 与 `PatchKitModels.swift` 中的锁定值是否一致。若不一致，核对输入和构建环境并同步锁定值，再编译工具并校验 kit。

```sh
git apply --unidiff-zero /path/to/Arknights-Bilibili-for-IOS/build84-swift.patch
./Bridge/tests/run_tests.sh
python3 Bridge/build_kit.py --upstream-kit /path/to/v7.5.1/profiles/2.7.91-76/kit
shasum -a 256 Packages/IPAPatcherCore/Sources/IPAPatcherCore/Resources/Kits/carrier-2.7.91/manifest.json

# 将 PatchKitModels.swift 的 lockedManifestSHA256 与本次实际生成的摘要核对
swift test --package-path Packages/IPAPatcherCore --filter IL2CPPAndOptionsTests
swift build --package-path Packages/IPAPatcherCore --product ipa-patcher-cli

mkdir -p ./output
Packages/IPAPatcherCore/.build/debug/ipa-patcher-cli verify-kit
Packages/IPAPatcherCore/.build/debug/ipa-patcher-cli match /path/to/Arknights-2.8.01.ipa
Packages/IPAPatcherCore/.build/debug/ipa-patcher-cli patch /path/to/Arknights-2.8.01.ipa ./output
```

自动匹配使用解密后的 2.8.01 / build 84 iOS 原包，结果为 `MATCHED [autoResolved]`。首次构建的包经诊断后，使用先前生成的诊断 IPA 作为输入，仅替换为新编译的修复版 `ABLoginBridge.dylib`，其他条目逐项对照 CRC 与字节数，完整 ZIP CRC 通过。最终 IPA 再压缩为 ZIP 并逐字节核验。构建前先创建输出目录，最终包需要签名后安装。

## 产物与验证

最终修复版文件名为 `Arknights-2.8.01-b84-bili-loginfix-unsigned.ipa`，SHA-256 为：

```text
ec415a3370dba1120a799dcca26d4afc82d05ae1a99bd247a529bfef79cc27df
```

对应压缩文件 `Arknights-2.8.01-b84-bili-loginfix-unsigned.ipa.zip` 的 SHA-256 为：

```text
d97c58ee62887c9a1eb5b87e2b7cd4acc6bba0e1ebfbc84a8376833d0ef86545
```

包内应用版本和运行时配置均为 2.8.01 / build 84。用户安装测试后反馈“没问题”，没有列明其他功能的测试结果。

## 后续版本维护

新版本先确认输入 IPA 的应用版本、build 和解密状态，再使用 `verify-kit`、`match` 检查旧桥接组件与工具对新输入的适配情况。自动匹配失败时保留完整报错，检查元数据版本、各表长度与记录关系。对任何新增布局，以独立数据交叉核对并用回归测试覆盖，随后重新运行匹配和打包。

打包成功后，校验输出版本、ZIP 完整性及组件摘要，再签名安装。使用 B 服账号在真机核实启动、登录、退出与再次登录。升级版本可能改变桥接接口或 SDK 行为，旧组件能否继续使用需要通过对应版本的实际测试确认。

## 历史实现记录（v7.5.1）

以下内容记录原作者的旧版实现，版本范围与命令均以当时的发布包为准。

同一个 iOS 客户端提供两个登录入口。玩家选择的渠道决定使用哪组配置，以及由游戏原有登录逻辑还是哔哩哔哩游戏 SDK 处理本次登录。电脑上的 Python 工具负责把桥接库 `ABLoginBridge.dylib` 和配套资源打进 IPA，手机上的桥接库负责处理渠道选择与 SDK 回调。

### 从选择渠道到登出

1. **选择渠道。** 登录页首次默认 B 服，之后记住玩家的选择。桥接库中的 `ABBootstrap` 提供 `channelMenu` 和 `selectChannel:` 方法。`ABChannelProfiles.plist` 分别保存 `official` 和 `bilibili` 两组配置，各有自己的 `AppId`、`AppKey`、`Channel` 和 `World`。
2. **官服登录。** 玩家选择官服时，桥接层沿用游戏原有的登录方法，由原客户端完成账号登录。
3. **B 服登录。** 玩家选择 B 服时，`ABLoginCoordinator` 将登录交给哔哩哔哩游戏 SDK。SDK 展示登录界面，并通过回调将结果交给协调器。库中可见登录成功、登录失败和登出三个独立入口，成功回调 `didLoginSuccessWithUid:accessKey:` 接收用户标识和 SDK 返回的凭据。
4. **重试与切换。** 按发布说明，进入游戏后渠道按钮隐藏，登出返回登录页后再次显示。玩家可以在下一次登录时改选渠道，也可以在取消或失败后重新发起登录。[上游发布说明](https://github.com/lazhire/Arknights-Bilibili-for-IOS/releases/tag/bat)

以上职责依据 2.7.91 / build 76 发布包中的渠道配置、`ABBuildInfo.json`、预编译桥接库的方法符号和作者说明整理。成功回调的存在能确认客户端接收 SDK 结果的入口。**服务端是否接受本次登录，仍需在真机上用 B 服账号验证。**

### 旧版后续维护

发布工具按 Bundle ID、版本号和 build 号精确选择适配配置。现有配置分别支持 2.7.81 / build 71 和 2.7.91 / build 76。遇到未知 build 时，工具会停止并生成 `compatibility-*.json`。

| 游戏更新情况 | 维护工作 |
| --- | --- |
| 仅更新游戏内资源，客户端 build 和登录流程均未变 | 通常可以继续使用已安装的修补包。 |
| 发布新 build，登录接口与现有桥接库兼容 | 可以沿用双渠道登录逻辑。为新 build 单独核对宿主二进制、补丁位置和配套资源，加入匹配的版本配置，再做封装校验。随后在真机上分别验证官服登录、B 服登录、失败重试和登出切换。 |
| 游戏或 B 站 SDK 改变登录接口、回调或鉴权流程 | 需要重新确认双方的接口约定，可能要修改并重新编译桥接库。要在 fork 中独立完成这类修改，需要取得桥接库源码及对应的构建说明。目前核对到的分支和发布附件提供的是预编译库。 |

### 旧版源码位置

| 核对位置 | 实际内容 |
| --- | --- |
| [fork 的 main 源码快照](https://github.com/MIKU-MIKU-39/Arknights-Bilibili-for-IOS/tree/dbc585ead1c8dd7f8ca1abb7ffa4cb09ec5c5817) | 此快照只有项目说明。 |
| [v2.7.81 分支快照](https://github.com/MIKU-MIKU-39/Arknights-Bilibili-for-IOS/tree/c89f482fdf2a289bb5de23466f37bd04ad8cd955) 和 [v2.7.91 分支快照](https://github.com/MIKU-MIKU-39/Arknights-Bilibili-for-IOS/tree/c4e9b7e3e1a9ca56d3fbe2d1e2367d2aea89671e) | 两者的 `arkpatch_decrypted.py`、`kit/manifest.json` 和 `kit/payload.zip` 内容相同，都对应 **2.7.81 / build 71**。前一个分支将工具放在子目录，后一个放在根目录。 |
| [上游发布附件 v7.5.1](https://github.com/lazhire/Arknights-Bilibili-for-IOS/releases/tag/bat) | 附件增加了 `ipa_tool.py` 和版本索引。**2.7.81 / build 71** 使用 `engines/v75.py`，**2.7.91 / build 76** 使用 `engines/v75_291.py`，各有独立的适配清单与组件。 |

### 旧版 IPA 打包流程

1. **选择版本。** 发布包的 `start.py` 要求工具根目录中恰好有一份 IPA。命令行入口 `ipa_tool.py` 则接受指定路径。`run()` 读取主应用的 `Info.plist`，扫描可识别的 Mach-O 文件，并按 Bundle ID、版本号和构建号匹配 `profiles/index.json`。`diagnose` 在找到配置后返回，`patch` 才调用对应引擎。
2. **核对输入。** 引擎的 `validate_input()` 检查应用目录、加密标记，以及清单中每个宿主二进制的架构和构建 UUID。清单要求这些文件各自只有一个 arm64 切片，因此同一 build 的通用框架也可能因额外带有 armv7 切片而被拒绝。引擎还会校验清单和组件包的 SHA-256，并核对每个待替换位置的原始字节。
3. **写入组件。** 以 build 76 为例，引擎按清单修改 `UnityFramework` 的指定区段，将 `ABLoginBridge.dylib`、渠道配置、SDK 资源、图标及配套的 `Info.plist` 写入新包。其余游戏资源从输入 IPA 复制。打包时过滤旧签名、描述文件和商店签名信息，输入文件始终以只读方式打开。
4. **校验并交付。** 引擎先写入 `.partial` 文件，重新打开后检查 ZIP CRC、文件清单、写入组件的 SHA-256，以及保留资源的大小与 CRC。通过后才将临时文件改名为 `*-unsigned.ipa`。`*.report.json` 记录文件变更和成品哈希，`compatibility-*.json` 记录版本选择与执行状态。安装前仍需另行签名。

发布包自带的 `test_dispatch` 和 `test_profile_291` 共 15 项离线测试，覆盖版本分发、异常输入、宿主 UUID 和补丁原始字节校验。
