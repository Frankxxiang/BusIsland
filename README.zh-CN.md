<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="Bus Island 应用图标" width="120" height="120">
</p>

<h1 align="center">Bus Island</h1>

<p align="center">
  常坐的公交，一点就到。<br>
  为夏洛茨维尔打造的个人 iPhone 公交追踪应用，在灵动岛和锁屏查看到站信息。
</p>

<p align="center">
  <a href="README.md" lang="en">English</a> · <strong>简体中文</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-17%2B-142430?labelColor=0B1118&amp;color=C4F5A5" alt="需要 iOS 17 或更新版本">
  <img src="https://img.shields.io/badge/UI-SwiftUI-C4F5A5?labelColor=142430" alt="使用 SwiftUI 构建">
  <img src="https://img.shields.io/badge/Status-Early_testing-C4F5A5?labelColor=142430" alt="处于早期测试阶段">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-C4F5A5?labelColor=142430" alt="开源协议：MIT"></a>
</p>

<p align="center">
  <a href="#界面预览">界面预览</a> ·
  <a href="#主要功能">主要功能</a> ·
  <a href="INSTALLATION_GUIDE.md">安装指南（英文）</a> ·
  <a href="https://github.com/Frankxxiang/BusIsland/issues">反馈与问题</a> ·
  <a href="#开源协议">开源协议</a>
</p>

> [!IMPORTANT]
> **Bus Island 目前处于早期测试阶段，尚未上架 App Store。** 我还没有加入 Apple Developer Program。欢迎阅读代码、本地构建并提供反馈。iPhone 应用和实时活动扩展仍需在真机或模拟器上构建和测试，具体进展见[验证记录（英文）](VALIDATION.md)。

## 界面预览

<p align="center">
  <img src="Preview/Overview.png" alt="Bus Island 界面预览：已收藏的到站信息、线路与站点选择，以及同时追踪两辆公交的展开式灵动岛" width="1000">
</p>

*预览图使用示例数据，在 macOS 上渲染 SwiftUI 界面生成，并非应用在 iPhone 上运行时的截图。*

## 主要功能

| 功能 | 说明 |
| --- | --- |
| 收藏线路与站点 | 保存常用行程，添加“家”“学校”“公司”或自定义标签。 |
| 到站信息 | 查看预计到站时间；同一站点服务双向线路时，可按方向筛选。 |
| 灵动岛与锁屏 | 在一条实时活动中，同时关注最多两辆已收藏的公交。 |
| 地图视图 | 在地图上查看最新公交位置和已收藏站点。 |
| 清晰的信息状态 | 区分实时预测、计划班次和需要刷新的信息。 |
| 可选后台更新 | 连接私人服务器，在应用进入后台后继续获取实时活动更新。 |

## 本地试用

Bus Island 需要 **iOS 17 或更新版本**。灵动岛展示需要配备灵动岛的 iPhone；其他受支持的 iPhone 可以显示锁屏实时活动。

1. 安装 Xcode 及 iOS 平台组件，打开 `BusIsland.xcodeproj`。
2. 设置自己的 Bundle Identifier 前缀，为应用和实时活动扩展两个 Target 选择签名团队。
3. 选择自己的 iPhone 作为运行设备，然后构建应用。

完整的安装、签名和可选后台更新服务器配置步骤见[安装指南（英文）](INSTALLATION_GUIDE.md)。本仓库提供源码，尚不提供已签名、可直接安装的 IPA。

## 为什么做这个项目

我做这个项目，是因为学校周边和夏洛茨维尔的公交系统在向乘客展示信息时，还有一些不够方便的地方。找到合适的线路、站点和到站时间，往往比日常出行应该花的精力更多。

Bus Island 是我为改善这个体验做的一次尝试：用更现代的 iPhone 界面呈现公共交通信息，让常用线路和站点随手可查。当前版本使用 Charlottesville Area Transit（CAT）的公共交通数据源。

## 数据与隐私

Bus Island 是独立的个人项目，使用 [CAT 的公共交通数据](https://www.charlottesville.gov/1843/GTFS-Data-for-Developers)，并非 CAT 或 ETA 的官方应用。到站时间为估算值。

应用不含数据分析或广告，无需注册账号，也不请求 GPS 定位。可选的后台更新服务器会保存推送更新所需的线路、站点、标签和会话令牌；配置与存储细节见[安装指南（英文）](INSTALLATION_GUIDE.md)。

## 反馈与开发

发现问题或有新想法？欢迎[提交 Issue](https://github.com/Frankxxiang/BusIsland/issues)，说明预期行为和实际情况，也欢迎分享本地试用的反馈。

后台更新、时刻表维护和开发检查方法见[安装指南（英文）](INSTALLATION_GUIDE.md)。已完成的检查和待完成的 iPhone 测试清单见[验证记录（英文）](VALIDATION.md)。

## 开源协议

Bus Island 的原创代码和文档采用 [MIT 协议](LICENSE)。你可以使用、修改和分发，包括用于商业用途和闭源项目，但需要保留版权和许可声明。软件按原样提供，不提供担保。

CAT/ETA 公交数据及其衍生数据，包括[内置时刻表](Resources/catalog.json)和[测试用公交数据快照](Tests/TransitCoreTests/Fixtures/)，属于第三方材料，不在本项目 MIT 协议的授权范围内。使用和再分发这些数据须遵守适用的上游条款，详见[数据来源（英文）](INSTALLATION_GUIDE.md#data-sources)。
