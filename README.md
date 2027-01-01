# FlickHalo-WeType

基于 [Gurara-nya/FlickHalo](https://github.com/Gurara-nya/FlickHalo)（GPL-3.0）改造的 **微信输入法（WeType）直通悬浮球与触控键盘**，面向运行原生 macOS 的触屏平板（如 [onepluspad-2pro-macos](https://github.com/yzddmr6/onepluspad-2pro-macos) / OPPO Pad 4 Pro / OnePlus Pad 2 Pro）。

保留了 FlickHalo 的悬浮球交互、环形滑动轮盘和成熟的浮动/扩大/分体触控键盘布局，将语音入口和键盘按键内核改为默认直连 **微信输入法（WeType）**（也兼容其他系统输入法）。

## 核心功能

1. **单点悬浮球 → 微信输入法语音输入**
   - 不弹内置草稿窗、不抢前台输入框焦点；
   - 发送带左键设备掩码的 **左 Option ⌥** 硬件事件（触发前可选自动切换到微信输入法）；
   - 因为底层信号与实体键盘左 Option 以及 [PenRemote](https://github.com/Nomothings/PenRemote) 笔侧键完全一致，**点悬浮球、按键盘 Option、按笔侧键可以任意混用来开始/结束同一次微信语音**；
   - 设置里支持切换触发热键（左/右 Option、左 Control、双击左 Control、双击 Fn、左 Shift）或切回内置听写。

2. **双击悬浮球 → 微信输入法直通触控键盘**
   - 默认处于 **系统直通模式（`.system`）**，内置 Rime 词库按需懒加载（不选不占内存）；
   - 所有字母、数字与标点经 macOS **Session Event Tap** 发送真实虚拟键码，由微信输入法完整接管候选栏、云词库与纠错；
   - 支持 **紧凑浮动版**（默认停靠右下角、自由拖动记忆）与 **底部扩大版 / 横屏分体版** 一键切换；
   - 键盘左下角「中 / 英」发送左 Shift 直接切换微信输入法中英文；点击微信候选词条或语音气泡不会误收起触控键盘；
   - 键盘工具栏上的麦克风键同样直接触发微信语音。

3. **单指环形指令轮盘**
   - 按住悬浮球向外一划即可触发复制、粘贴、全选、回车发送、撤销、剪切等常用操作（支持内圈 8 槽 / 内外双圈 16 槽自由自定义，可在设置里关闭外圈只留单圈）；
   - 轮盘内置命令新增「微信语音」；长按球体可自由拖动位置。

## 安装与使用

1. 前往 [Releases](https://github.com/Nomothings/FlickHalo-WeType/releases) 下载 `FlickHalo-WeType-macOS-arm64.zip`，解压后将 `FlickHalo-WeType.app` 拖入 `/Applications`。
2. 首次打开若提示未公证，可在终端执行一次：
   ```bash
   xattr -cr /Applications/FlickHalo-WeType.app
   ```
3. 授予 **辅助功能** 权限（macOS 27.3 对应「系统设置 → 隐私与安全性 → 辅助功能 / 系统与 App 保护覆盖」），以便发送按键与监听输入框焦点。
4. 在微信输入法设置中确认语音输入快捷键为 **左 Option ⌥**（默认即支持，或在本应用「设置 → 听写」里改成你自己的触发键）。

> 独立 Bundle ID（`io.github.nomothings.FlickHaloWeType`），与原版 `FlickHalo.app` 互不冲突；日常使用建议退出原版避免出现两个悬浮球。

## 从源码构建

需要 macOS 15+ 与 Swift 6 工具链：

```bash
swift run FlickHaloVerify
bash scripts/build_app.sh release
```

构建产物位于 `dist/FlickHalo-WeType.app`。

## 开源许可与致谢

- 上游项目：[Gurara-nya/FlickHalo](https://github.com/Gurara-nya/FlickHalo)（v1.3.0）
- 许可协议：遵循上游 **GNU General Public License v3.0（[LICENSE](LICENSE)）**。
