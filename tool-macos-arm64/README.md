# macOS 一键修补工具

<!-- Created by Xuyiming -->

适用于 Apple Silicon Mac 和 macOS 14 或更高版本。工具包需要完整保留 `ipa-patcher-cli`、`IPAPatcherCore_IPAPatcherCore.bundle` 和 `一键修补.command`。

1. 将一份已解密的明日方舟原始 `.ipa` 放到 `一键修补.command` 所在目录。该目录应只有这一份 `.ipa`。
2. 双击 `一键修补.command`。程序先校验工具组件，再执行自动匹配和打包。
3. 完成后在 `output` 下的独立时间目录中找到 `.ipa.zip`、未签名 `.ipa` 和 `patch.log`。解压 ZIP 后使用签名工具安装。

每次运行都创建新的输出目录，并保留输入 IPA。如果自动匹配发现游戏结构不兼容，程序会停止；可将 `patch.log` 用于排查。生成的包需要在设备上验证启动和登录。

输入 IPA 已是压缩格式，最终 ZIP 的大小可能接近原文件。准备足够磁盘空间，以容纳未签名 IPA 和 ZIP 两份输出。
