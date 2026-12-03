#!/bin/zsh
# Created by Xuyiming on 2026/12/03.
# 双击后处理与工具同目录的原始 IPA，并将结果写入独立目录。

setopt NULL_GLOB PIPE_FAIL

tool_dir=${0:A:h}
cli="$tool_dir/ipa-patcher-cli"
bundle="$tool_dir/IPAPatcherCore_IPAPatcherCore.bundle"

finish() {
    local code=$1
    if [[ -t 0 ]]; then
        printf '\n按回车键关闭窗口…'
        read -r
    fi
    exit "$code"
}

if [[ $(/usr/bin/uname -m) != arm64 ]]; then
    print -u2 -- '此工具需要 Apple Silicon Mac。'
    finish 1
fi

macos_version=$(/usr/bin/sw_vers -productVersion)
if (( ${macos_version%%.*} < 14 )); then
    print -u2 -- '此工具需要 macOS 14 或更高版本。'
    finish 1
fi

if [[ ! -x "$cli" || ! -d "$bundle" ]]; then
    print -u2 -- '工具文件不完整，请完整解压工具包后重试。'
    finish 1
fi

# 只读取工具目录的 IPA，避免误选上次输出的文件。
inputs=("$tool_dir"/*.ipa(N.))
if (( ${#inputs} != 1 )); then
    print -u2 -- "请在工具目录放入恰好一份原始 IPA，当前找到 ${#inputs} 份。"
    finish 1
fi

if ! /bin/mkdir -p "$tool_dir/output"; then
    print -u2 -- '无法创建输出目录，请检查该目录的写入权限。'
    finish 1
fi

output_dir=$(/usr/bin/mktemp -d "$tool_dir/output/$(/bin/date +%Y%m%d-%H%M%S)-XXXXXX")
if [[ -z "$output_dir" || ! -d "$output_dir" ]]; then
    print -u2 -- '无法创建独立输出目录。'
    finish 1
fi
log="$output_dir/patch.log"

print -- '正在校验工具组件…'
if ! "$cli" verify-kit 2>&1 | /usr/bin/tee "$log"; then
    print -u2 -- "组件校验失败，详见 $log"
    finish 1
fi

print -- '正在修补 IPA，请保持窗口打开…'
if ! "$cli" patch "${inputs[1]}" "$output_dir" 2>&1 | /usr/bin/tee -a "$log"; then
    print -u2 -- "修补失败，详见 $log"
    finish 1
fi

# 工具成功后应只有一个 IPA，ZIP 与它放在同一独立目录。
outputs=("$output_dir"/*.ipa(N.))
if (( ${#outputs} != 1 )); then
    print -u2 -- "修补结束后找到 ${#outputs} 个 IPA，请查看 $log。"
    finish 1
fi

archive="${outputs[1]}.zip"
if ! /usr/bin/zip -q -j "$archive" "${outputs[1]}"; then
    print -u2 -- "压缩失败，未签名 IPA 保存在 $output_dir"
    finish 1
fi
if ! /usr/bin/unzip -tq "$archive"; then
    print -u2 -- "压缩包校验失败，请检查 $archive"
    finish 1
fi

print -- "完成。压缩包：$archive"
print -- "未签名 IPA：${outputs[1]}"
print -- "日志：$log"
print -- '请使用签名工具安装，然后在设备上测试。'
finish 0
