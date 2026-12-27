# Omni-Nook

**Omni-Nook** 是一款面向 **iOS 与 Android** 的**语音优先（Voice-First）全双工 AI 陪伴与效率助手 APP**。

用户打开应用即可像打电话一样与可切换的虚拟形象（**抽象流动光晕** / **可爱小动物**）自然交谈，支持随时打断与摄像头视觉感知；每天对话结束后，虚拟形象会按用户偏好的文风沉淀一份专属的**每日对话笔记**。

---

## 核心定位与分期边界

```mermaid
flowchart LR
    subgraph P1["Phase 1: 初版 MVP (当前范围)"]
        A1["全双工语音/电话对话 (文字为辅)"]
        A2["双虚拟形象切换 (Shader光晕 / Rive小动物)"]
        A3["摄像头按需视觉感知"]
        A4["云端大模型每日自定义风格笔记"]
        A5["本地 SQLite 数据存储 + 设置页"]
    end

    subgraph P2["Phase 2: 进阶扩展 (后续演进)"]
        B1["电脑端 ACP Bridge 接入本地 Coding Agent"]
        B2["多传感器环境上下文融合"]
        B3["LiveKit / WebRTC 弱网通话网关升级"]
    end

    P1 --> P2
```

- **技术基线**：Flutter 跨平台 + 移动端原生硬件回声消除（AEC）+ WebSocket（`semantic-v5`）无自建后端直连 **MiniCPM-o 5.5 API** + `Drift` (SQLite) 本地存储。
- **架构渊源**：交互策略参考 OpenBMB **DuFlex** 范式，客户端前后台解耦参考 **CPM-o Desktop** 的 `AgentBus` 双循环思想。

---

## 快速开始与本地构建（Phase 1 MVP）

当前仓库已完成 **Flutter 3.50+ (iOS & Android)** 客户端工程落地（位于 `app/` 目录），采用**通用可扩展多服务商架构**（已内置 **Google Gemini Live + LLM**、**豆包 Doubao V3 实时语音 + 火山方舟 Responses/Chat LLM**、**MiniCPM-o 5.5 (`semantic-v5`)** 与自定义 OpenAI 兼容笔记模型）：

- **默认共享密钥**：实时语音与每日笔记默认共用同一家服务商配置，亦可在设置页开启「每日笔记使用独立模型」拆分配置。
- **缓存命中率与降费优化**：统一抽象 `PromptCacheOptimizer` 与可注入 `ProviderCacheStrategy`（Google `contextWindowCompression` / `cachedContents` + 隐式前缀缓存；豆包方舟 `Responses API` 前缀缓存与 `previous_response_id` 复用），配合上行静音门控与 1fps 画面去重。
- **双采样率硬件 AEC**：iOS `VoiceProcessingIO` 与 Android `AcousticEchoCanceler` 支持 16kHz 上行采集 + 24kHz/16kHz 下行播放。

```bash
# 运行代码格式检查、静态分析、全量测试，并构建 Android Release APK & AAB
./scripts/build_local.sh --android-only

# 本机安装 Xcode 后，可执行双端（Android + iOS 无签名 IPA）一键本地打包
./scripts/build_local.sh
```

> 本地产物统一输出至 `dist/`（已忽略不入库）：`dist/android/Omni-Nook-android-release.apk`、`.aab` 及 `dist/ios/Omni-Nook-ios-unsigned.ipa`。

---

## 文档导航地图

所有产品与架构设计基线收敛于 `docs/` 目录：

| 序号 | 文档 | 核心内容 | 主要读者 |
| :--- | :--- | :--- | :--- |
| 00 | [技术选型与调研报告](./docs/00-tech-research-report.md) | MiniCPM-o 5.5 能力评估、Flutter 跨端对比、全双工 AEC 与传输方案决策 | 全员 / 技术负责人 |
| 01 | [APP 产品定义文档 (PRD)](./docs/01-product-definition.md) | 用户场景、初版三大模块功能清单、MVP 与二期范围边界、验收指标 | 产品 / 设计 / 开发 |
| 02 | [系统架构规划文档](./docs/02-architecture-plan.md) | Flutter 端侧分层架构、硬件 AEC 音频链路、`AgentBus` 总线、本地表结构与二期扩展槽 | 客户端 / 架构开发 |
| 03 | [UI & UX 设计规范文档](./docs/03-ui-ux-design.md) | “去聊天框化”设计原则、三页信息架构、双虚拟形象 6 种状态映射与异常体验 | UI / UX / 动效设计 / 前端 |
| 04 | [DuFlex 核心思路落地指南](./docs/04-duflex-reference-guide.md) | 如何将 DuFlex 的“怎么看、怎么听说、怎么行动呈现”转化为移动端工程策略 | 产品 / 客户端开发 |
| 05 | [CPM-o Desktop 借鉴与裁剪指南](./docs/05-cpm-o-desktop-reference-guide.md) | 对照 `CPM-o Desktop` 真实源码模块，明确移动端“该借鉴什么、该舍弃什么” | 客户端 / 协议开发 |

---

## 多人协作说明

团队成员参与文档修订、UI/动效资产提交或后续代码开发前，请先阅读 [CONTRIBUTING.md](./CONTRIBUTING.md)。
