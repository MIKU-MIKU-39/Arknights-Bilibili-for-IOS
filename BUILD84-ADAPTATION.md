# 明日方舟 2.8.01 / build 84 适配记录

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
