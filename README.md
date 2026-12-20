# Lucky Speeder

**Lucky Speeder（幸运加速器）** 是一个面向 iOS 应用的游戏速度调节工具。它通过注入动态库（Dylib）并 Hook 系统时间接口，尝试改变游戏感知到的时间流逝速度。

> **当前版本说明：** 项目仍处于逐步迁移和验证阶段。当前实现仅保留 Spade（♠）模式，底层主要 Hook `gettimeofday`。CI 构建成功不代表已经通过所有设备、系统版本或游戏的真机验证。

## 功能介绍

- **悬浮球控制：** 通过屏幕边缘的悬浮球打开或收起控制面板。
- **悬浮球吸边：** 拖动悬浮球后会自动吸附到屏幕边缘，并独立保存悬浮球的位置。
- **面板位置记忆：** 控制面板首次展开时显示在屏幕中央；手动拖动后会单独保存面板位置，下次展开时恢复。收起面板后，悬浮球回到原来的位置。
- **速度调节：** 支持预设倍率、自定义数值，以及加减按钮调整。
- **细粒度调节：** 当前倍率小于或等于 1× 时，加减按钮以 0.1× 为步进；高于 1× 时使用较大的分档步进。
- **一键重置：** 重置按钮将倍率设为 1×。
- **触感反馈：** 倍率实际发生变化时提供轻触反馈。
- **面板拖动：** 控制面板的空白区域可用于拖动；按钮点击仍用于执行对应操作。
- **长按调节：** 长按加号或减号可连续调整倍率。
- **手势保护：** 提供滑动保护设置，用于减少游戏操作与悬浮控制手势之间的冲突。
- **后台处理：** 应用进入后台时会尝试暂时恢复到 1×，回到前台后再恢复先前设置的倍率。

## 使用方式

本项目构建产物是 **`LuckySpeeder.dylib` 动态库**，不是可直接安装的 IPA，也不是独立游戏应用。

大致使用流程：

1. 使用本仓库的 Xcode 工程或 CI 工作流构建 iOS 动态库。
2. 在具备相应注入能力和权限的设备或环境中，将 `LuckySpeeder.dylib` 注入目标应用。
3. 启动目标应用，使用屏幕上的悬浮球打开控制面板。
4. 选择预设倍率或输入自定义倍率，点击播放/暂停控制速度 Hook。

注入方式取决于设备系统版本、签名状态和所使用的注入工具。请确认你了解相关风险，并只在自己有权测试的应用和设备上使用。项目本身不提供 IPA 注入器，也不保证所有注入环境都兼容。

## 当前实现与已知限制

### 时间 Hook 范围

目前底层的主要时间处理位于 `LuckySpeeder.c`，通过 Hook `gettimeofday` 并调整其返回时间来实现倍率变化。

**这并不等于完整接管 iOS 的所有时钟来源。** 目前尚未完整覆盖或验证以下时间接口及引擎专用计时机制：

- `clock_gettime`
- `mach_absolute_time`
- `CACurrentMediaTime`
- 游戏引擎或应用内部的专用计时逻辑

因此，不同游戏可能表现不同：有些游戏可能有效，有些可能部分有效，也有些可能完全无效。改变时间接口还可能影响应用内部逻辑，导致计时异常、动画异常或崩溃。

### 兼容性与测试状态

- 工程的最低构建目标设置为 iOS 13.1；这不代表所有 iOS 版本和设备都已完成运行验证。
- 项目维护过程中的实际测试能力有限，低于 iOS 15 的系统版本目前无法保证测试覆盖。
- visionOS、tvOS 等平台不属于当前主要验证目标。
- GitHub Actions 的构建通过只说明对应构建任务成功，**不代表动态库已在真机成功注入，也不代表目标游戏运行正常或倍率准确**。
- 真机注入、不同系统版本、不同游戏引擎的兼容性仍需逐项验证。

## 项目结构

| 文件 | 作用 |
| --- | --- |
| `LuckySpeeder.c` | 底层时间 Hook 与倍率时间计算，目前主要处理 `gettimeofday` |
| `LuckySpeederWrap.h/.m` | 旧接口兼容层，供上层控制代码调用 |
| `SpeedController.h/.m` | 速度控制器封装，管理运行状态和倍率设置 |
| `LuckySpeederView.h/.m` | 悬浮球、控制面板及用户交互 |
| `Main.m` | 动态库入口、悬浮界面注入及触摸事件处理 |
| `fishhook.c` | 符号重绑定相关实现 |
| `LuckySpeeder.xcodeproj` | Xcode 工程 |
| `.github/workflows/` | GitHub Actions 自动构建工作流 |

当前代码采用渐进式迁移结构：上层已引入 `SpeedController`，但底层时间处理仍沿用现有实现，尚未完成完整的时钟引擎重构。

## 构建

### 使用 Xcode（推荐）

在 macOS 上打开 `LuckySpeeder.xcodeproj`，选择 `LuckySpeeder` Scheme，并使用 iOS Device SDK 构建。

也可以通过命令行构建：

```bash
xcodebuild \
  -project LuckySpeeder.xcodeproj \
  -scheme LuckySpeeder \
  -sdk iphoneos \
  -configuration Release \
  CODE_SIGNING_ALLOWED=NO
```

该命令用于构建未签名的 iOS 动态库。实际输出位置以 Xcode 的构建设置和 DerivedData 配置为准。

### macOS 旧构建脚本

仓库保留了旧构建脚本，可在 macOS 环境中尝试：

```bash
bash build.sh arm64-apple-ios
```

### Linux 交叉编译参考

Linux 环境需要准备兼容的 iOS SDK、Clang 和 LLD。以下命令是交叉编译参考示例，SDK 版本及工具链是否兼容需要根据环境调整：

```bash
wget https://github.com/theos/sdks/releases/download/master-146e41f/iPhoneOS16.5.sdk.tar.xz
tar -xf iPhoneOS16.5.sdk.tar.xz

clang -shared \
  -target arm64-apple-ios13.1 \
  -isysroot iPhoneOS16.5.sdk \
  -fobjc-arc \
  -O3 \
  -flto \
  -fvisibility=hidden \
  -Wl,-x \
  -fuse-ld=lld \
  fishhook.c LuckySpeeder.c LuckySpeederWrap.m SpeedController.m LuckySpeederView.m Main.m \
  -framework Foundation \
  -framework UIKit \
  -framework CoreGraphics \
  -o LuckySpeeder.dylib
```

## 演示

项目演示视频：

<https://github.com/user-attachments/assets/7937883f-74ab-450e-8a96-cf7ce4b8da43>

## 相关文档

- [更新日志（CHANGELOG.md）](CHANGELOG.md)
- [GitHub Actions 构建记录](https://github.com/xiamucode/xiamuspeedre/actions)
- [项目源码](https://github.com/xiamucode/xiamuspeedre)

## 免责声明

本项目仅供学习、研究和个人测试使用。请遵守当地法律法规、目标应用的服务条款及相关平台规则。请自行评估注入动态库和修改应用计时行为带来的风险；作者不对因使用本项目造成的数据丢失、账号限制、应用异常或设备问题承担责任。
