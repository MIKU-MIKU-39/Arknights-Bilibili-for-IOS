# Arknights-Bilibili-for-IOS

<!-- Created by Xuyiming -->

这是明日方舟 iOS 的官服与 B 服登录修补工具。当前一键工具适用于 **Apple Silicon Mac、macOS 14 或更高版本**。

## 使用

1. 下载 [tool-macos-arm64.zip](./tool-macos-arm64.zip) 并完整解压。
2. 将一份已解密的明日方舟原始 `.ipa` 放入解压后的工具目录。该目录应只有这一份 IPA。
3. 双击 `一键修补.command`。工具会先校验组件，再自动匹配并修补。
4. 完成后，在 `output` 下的独立时间目录中找到未签名 `.ipa`、`.ipa.zip` 和 `patch.log`。解压 ZIP 后用签名工具安装。

工具保留输入 IPA，每次运行创建新的输出目录。自动匹配发现游戏结构不兼容时会停止，可使用 `patch.log` 排查。输入 IPA 已是压缩格式，输出 ZIP 可能与其大小接近，请为 IPA 和 ZIP 两份输出预留足够空间。

修补生成的是未签名 IPA，使用签名工具安装后需在设备上验证启动和登录。项目不提供 IPA 来源、解密或签名服务。工具不联网，也不索要账号或证书。

## 源码与适配记录

[实施与适配记录](./IMPLEMENTATION.md) 包含 2.8.01 / build 84 的修复、验证、重建步骤和后续版本维护说明。[build84-swift.patch](./build84-swift.patch) 保存基于上游 Swift 工具 v1.1.0 的源码改动。

原作者 v7.5.1 的 Windows 批处理工具和历史版本说明见[原项目发布页](https://github.com/lazhire/Arknights-Bilibili-for-IOS/releases/tag/bat)。原作者后续也发布了 [2.8.01 的 v7.6](https://github.com/lazhire/Arknights-Bilibili-for-IOS/releases/tag/v2.8.01)。
