# 05. CPM-o Desktop 架构借鉴与裁剪指南

> **上游参考仓库**：[GitHub - OpenBMB/CPM-o-Desktop](https://github.com/OpenBMB/CPM-o-Desktop)

## 1. 核心参考原则：借其“神”，弃其“壳”

`CPM-o Desktop` 是 OpenBMB 官方专门为 **MiniCPM-o 5.5** 打造的桌面端全双工智能体框架（基于 TypeScript + Node.js + Tauri）。

由于 Omni-Nook 运行在 **iOS 与 Android 移动端沙盒**（基于 Flutter / Dart），我们**不能也不应照搬它的 Tauri 桌面外壳与 Node 本地服务**，而是重点抽取它在**全双工实时协议封装、前后台双循环解耦（`AgentBus`）、前台记忆拼装以及虚拟宠物状态联动**上的成熟架构设计。

---

## 2. 桌面端到移动端的架构映射图

```mermaid
flowchart LR
    subgraph Desktop["CPM-o Desktop (上游桌面端源码)"]
        D_Shell["desktop/ (Tauri 壳) + admin-server"]
        D_Proto["packages/protocol (o5-events / voice / photo)"]
        D_Bus["packages/protocol/src/bus.ts (AgentBus 双循环)"]
        D_Pet["docs/desktop-pet.md & pet-live2d.md + card.ts"]
        D_Mem["docs/foreground-memory.md + prompt-segments.ts"]
        D_ACP["docs/sub-agents.md & coding.ts (本地 CLI ACP)"]
    end

    subgraph Mobile["Omni-Nook (Flutter 移动端落地)"]
        M_Drop["舍弃: 改为单 Flutter 客户端 + 本地 Drift SQLite"]
        M_Proto["复现为 Dart 协议层: semantic-v5 WebSocket 客户端"]
        M_Bus["复现为 Dart Stream 总线: 隔离前台语音与后台写笔记"]
        M_Avatar["升级为双形象舞台: Impeller Shader 光晕 + Rive 小动物 + 轻卡片"]
        M_Mem["映射为本地记忆注入: SQLite 近期每日笔记摘要拼装"]
        M_Phase2["延后至 Phase 2: 手机端通过远程 ACP Bridge 调电脑 Agent"]
    end

    D_Shell -.->|"裁剪舍弃"| M_Drop
    D_Proto ==>|"核心协议移植"| M_Proto
    D_Bus ==>|"核心架构移植"| M_Bus
    D_Pet ==>|"交互体验移植"| M_Avatar
    D_Mem ==>|"上下文策略移植"| M_Mem
    D_ACP -.->|"二期远程化改造"| M_Phase2
```

---

## 3. 模块级借鉴与裁剪对照清单

开发团队在查阅 `OpenBMB/CPM-o-Desktop` 源码时，可按以下清单精准定位参考文件，避免在无关桌面代码上浪费时间：

### 3.1 Phase 1 重点借鉴模块（必看）

| 上游文件 / 文档路径 | 核心设计价值 | Omni-Nook (Flutter) 落地方式 |
| :--- | :--- | :--- |
| `docs/architecture.md`<br>`packages/protocol/src/bus.ts` | **前后台双循环与 `AgentBus`**：将毫秒级实时语音会话与秒/分钟级后台任务彻底解耦，维护稳定的任务与调用 ID | 在 Dart 侧建立轻量 `AgentBus`，确保通话过程中即使触发“生成每日总结”或写入数据库，也绝不卡顿音频流与 60/120fps 形象动画 |
| `packages/protocol/src/o5-events.ts`<br>`voice.ts` / `photo.ts` | **MiniCPM-o 5.5 实时流协议（`semantic-v5`）**：定义了全双工音频块、图像帧、打断信号、会话级工具调用的标准事件格式 | 直接参照其 TypeScript 类型定义编写 Dart 序列化模型与 WebSocket 状态机，减少协议联调踩坑 |
| `packages/protocol/src/card.ts`<br>`show-card-tool.ts` | **非打扰式卡片呈现**：将结构化结果转化为界面卡片而非生硬语音播报 | 用于实现通话/首页中的“今日笔记已生成”轻提示卡片及未来的任务状态卡 |
| `docs/foreground-memory.md`<br>`prompt-segments.ts` | **前台轻量记忆分段拼装**：按新鲜度与段落动态组织前台语音模型可见的上下文 | 用于在每次拨通电话时，从本地 SQLite 提取最近每日笔记摘要与用户自定义偏好，模块化拼装会话初始上下文 |
| `docs/desktop-pet.md`<br>`docs/pet-live2d.md` | **虚拟形象与实时语音状态绑定**：将连接态、收音态、思考态、播报态与桌宠动作解耦映射 | 演进为 Omni-Nook 的 `AvatarStage` 标准接口，同时驱动 **GLSL 流动光晕** 与 **Rive 可爱小动物** |

### 3.2 Phase 1 明确舍弃模块（无需投入）

| 上游文件 / 目录路径 | 舍弃原因 | 移动端替代方案 |
| :--- | :--- | :--- |
| `desktop/` (Tauri) & `apps/` (Web UI) | 桌面窗口与多进程 Web 管理台不适用于移动原生体验 | 纯 Flutter 跨端 UI（iOS & Android） |
| `packages/admin-server/` | 初版采用无自建后端架构，无需在手机里跑本地 HTTP 管理服务端 | 端内 Repository 层直接读写 `Drift (SQLite)` 与系统安全存储 |
| `system-audio.ts` & `cua.ts` | 桌面系统声卡内录与键鼠屏幕操控（Computer Use）受移动端系统沙盒限制且偏离产品场景 | 替换为手机通话级硬件 AEC 麦克风采集 + 前后置摄像头按需抽帧 |

### 3.3 Phase 2 延后参考模块（二期接入本地 Coding Agent 时查阅）

- **参考路径**：`docs/sub-agents.md`、`docs/coding-front-door.md`、`packages/protocol/src/coding.ts`、`agent-runner.ts`。
- **二期改造思路**：`CPM-o Desktop` 是在同一台电脑上通过本地进程 stdio 运行 **ACP（Agent Client Protocol）** 来调度 `Codex`、`Claude Code`、`DeepSeek Harness` 等工具。在 Phase 2 中，我们只需把这一小块拆成运行在用户 Mac/PC 上的轻量伴侣守护进程（**Omni-Nook ACP Bridge**），手机 APP 通过安全 WebSocket 远程发送语音整理好的开发指令并接收权限审批卡片，即可无缝接通 `Antigravity`、`Codex`、`Workbuddy` 等桌面智能体。
