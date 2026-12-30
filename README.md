# RimeDou

macOS 菜单栏工具。用右 Command 或鼠标侧键调用豆包、千问或 Chatterfly，语音结束后继续用原输入法打字。**只需一种语音工具，鼠须管可选**。日常输入法可以是系统 ABC、系统拼音或鼠须管等。

当前源码版本为 **v3.1.1（328）**，支持 Chatterfly 语音来源。预编译应用面向 Apple Silicon（arm64）。版本变化见[更新记录](CHANGELOG.md)。

## 安装与启用

GitHub 最新公开安装包为 [v3.1.1（328）](https://github.com/moc2216/rimedou/releases/tag/v3.1.1)，支持豆包、千问和 Chatterfly。

1. 使用 macOS 15 或更新版本，安装所需语音来源。豆包和千问需在系统输入法列表启用。Chatterfly 使用它自身的全局语音功能。
2. 将 `rimedou.app` 放入“应用程序”并打开。首次使用按权限窗口提示授予“辅助功能”和“输入监控”权限。
3. 在语音输入法自身设置中启用全局语音快捷键。千问需启用短按唤起。Chatterfly 需设为点按开始、再次点按结束。
4. 从 RimeDou 菜单打开配置，填写与输入法自身一致的语音键，保存并点击“重新加载配置”。
5. 切到日常输入法，在 RimeDou 菜单选择语音来源，再点按右 Command 开始语音。千问从当前输入法直接接收其原生语音快捷键，完成后 RimeDou 再恢复调用前的输入法。

未检测到语音来源、所选来源不可用或尚未配置时，RimeDou 不占用语音快捷键。若卸载了已选来源，请从菜单手动改选。RimeDou 不会把语音自动转交给另一家。

更新安装时，先备份原应用和配置并退出旧 RimeDou。签名变化后可按权限窗口提示重新授权。

## 日常操作

| 操作 | 豆包 | 千问与 Chatterfly |
|---|---|---|
| 点按右 Command 或第二触发键 | 开始语音 | 开始语音 |
| 再次点按任一入口 | 请求停止，等待语音窗口完成后恢复 | 请求停止，等待语音窗口完成后恢复 |
| 录音时输入普通键 | 结束语音，恢复后补发结束键 | 继续录音 |
| 录音时按单独 Esc | 按豆包自身行为处理 | 把 Esc 交给输入法，窗口关闭后恢复 |
| 等待识别及恢复时打字 | 暂存在内存，恢复后按顺序补发 | 暂存在内存，恢复后按顺序补发 |

两个入口都使用菜单中选定的语音来源。语音进行中、等待识别或恢复期间，来源切换和配置重载暂不可用。

## 配置示例

配置文件位于 `~/Library/Application Support/rimedou/config.json`。以下示例使用右 Command 作为键盘入口，将鼠标入口设为左 Shift＋左 Option＋Z。

```json
{
  "triggerHotkey": "RightCommand",
  "triggerHotkey2": "LeftShift+LeftOption+Z",
  "doubao_VoiceHotkey": "RightControl",
  "qianwen_VoiceHotkey": "LeftShift+LeftControl",
  "chatterfly_VoiceHotkey": "LeftCommand+LeftOption+B"
}
```

示例中的豆包语音键为右 Control，千问为左 Shift＋左 Control，Chatterfly 为左 Command＋左 Option＋B。请在语音工具自身设置中使用对应组合。千问和 Chatterfly 的语音键由用户填写。

字段说明、英文按键名称、单输入法配置和可放入 JSON 的参考区见[配置说明](docs/configuration.md)。旧字段 `voiceHotkey`、`qianwenVoiceHotkey` 仍可读取，新名称优先。

## 鼠标侧键

在 Mac Mouse Fix 等鼠标工具中，将侧键映射为与 `triggerHotkey2` 完全一致的键盘组合。例如上面的配置对应 `⇧⌥Z`，请使用组合键点按映射。

RimeDou 通过系统键盘事件接收侧键映射。主触发键和第二触发键都支持开始、再次点按结束。鼠标型号及映射软件的适配范围见[验证记录](docs/validation.md)。

## 故障恢复

- 菜单栏图标旁出现感叹号时，打开菜单查看具体原因，确认语音已结束并切回 RIME 或日常输入法。
- 暂存补发受阻时，RimeDou 会自动暂停快捷键，让日常打字恢复。回到原输入窗口后，可从菜单重新启用并继续补发。
- 需要放弃未补发按键时，确认语音已结束并关闭厂商窗口后，选择“确认语音已结束，丢弃暂存并恢复快捷键”。工具会核对当前状态，必要时主动恢复日常输入法，完成后重新启用快捷键。恢复受阻时会弹窗说明原因，暂存保留。
- 无法唤起时，先直接测试输入法配置的原生语音键，再核对 RimeDou 配置、菜单来源和日志。

补发会检查输入源及原 App、窗口的状态。暂存上限为 2048 个键盘事件，达到上限会提示停止输入并处理。退出前可按菜单提示完成恢复，或明确选择“确认语音已结束，丢弃暂存并退出”。

## 从源码构建

需要支持 Swift 6 的 Xcode 工具链。

```bash
swift test
swift build -c release
./scripts/build-app.sh
```

打包输出位于 `build/rimedou.app`。脚本可通过 `CODE_SIGN_IDENTITY` 指定签名身份，默认选择本机可用身份，缺少身份时使用 ad-hoc 签名。

仓库的 macOS CI 会执行测试、release 构建和应用元数据检查。上传后的 CI 结果需在 GitHub 查看。本地验证结果见[验证记录](docs/validation.md)。

## 开发与隐私

- [文档索引](docs/README.md)包含配置、实现机制和人工验收步骤。
- `Sources/RimeDouCore` 包含配置、键盘事件、语音会话和输入法恢复，`Sources/rimedou` 包含菜单和权限窗口。
- 自动测试使用模拟输入法及窗口状态，运行测试无需启动语音。
- RimeDou 运行时无第三方依赖和网络请求。暂存事件只在内存中用于恢复后补发，日志记录状态及事件数量。
- 窗口观察只使用窗口 ID、可见性和进程身份。语音识别由选定输入法提供，遵循该输入法自身的数据处理设置。

本项目使用 [MIT License](LICENSE)。
