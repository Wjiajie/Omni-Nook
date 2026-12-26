# 02. 系统架构规划文档

## 1. 架构设计原则

1. **无自建后端直连（Phase 1）**：移动端直接管理安全密钥、本地数据库与外部模型连接，降低初版研发与运维复杂度。
2. **前后台双循环解耦（源自 `CPM-o Desktop`）**：前台实时语音/动画线程与后台耗时任务（写每日笔记、未来调外部 Agent）通过端内异步消息总线 `AgentBus` 隔离，互不阻塞。
3. **感知与呈现受控（源自 `DuFlex`）**：摄像头抽帧频率、打断策略与 UI 反馈形式由独立策略层统一调度。
4. **插件化预留 Phase 2 槽位**：后台执行器与感知源均采用接口抽象，二期接入电脑端 Coding Agent（ACP 协议）和传感器时无需推翻重来。

---

## 2. 客户端分层架构图

```mermaid
flowchart TD
    subgraph Presentation["1. 表现与动效层 (Flutter UI & Impeller)"]
        StagePage["舞台通话页 (电话控制 / 摄像头小窗 / 折叠字幕抽屉)"]
        AvatarEngine["统一虚拟形象容器 (AvatarStage 接口)"]
        ShaderSkin["皮肤 A: 抽象流动光晕 (GLSL FragmentProgram)"]
        RiveSkin["皮肤 B: 可爱小动物 (Rive 状态机)"]
        NotesPage["每日笔记页 (时间轴 / 风格切换 / Markdown 编辑)"]
        SettingsPage["设置页 (形象音色 / API Key / 数据导出)"]
    end

    subgraph DuFlex["2. DuFlex 感知与交互策略层"]
        NativeAudio["原生硬件 AEC 音频桥接 (iOS VoiceProcessingIO / Android AEC)"]
        FrameSampler["摄像头抽帧器 (1fps / 说话触发压缩 JPEG)"]
        OutputRouter["多模态呈现路由 (语音播放 vs 静默 UI 卡片提示)"]
        SensorSlot["[Phase 2 预留] 传感器上下文聚合器"]
    end

    subgraph Core["3. 核心会话与调度层"]
        RealtimeSession["前台实时会话引擎 (semantic-v5 WebSocket 客户端)"]
        AgentBus["端内 AgentBus (异步事件与后台任务总线)"]
        NoteGenerator["每日笔记生成服务 (对话聚合 + 风格 Prompt 拼装)"]
        ACPSlot["[Phase 2 预留] ACP 远程智能体客户端"]
    end

    subgraph Storage["4. 本地持久化层"]
        DriftDB[("Drift (SQLite): 对话记录 / 每日笔记 / 风格模板")]
        SecureStore[("Keychain / Keystore: 模型 API Keys")]
    end

    subgraph Remote["外部服务"]
        MiniCPM["MiniCPM-o 5.5 实时流式 API"]
        CloudLLM["云端复杂大模型 API (OpenAI 兼容 REST/SSE)"]
        DesktopACP["[Phase 2] 电脑端 ACP Bridge (Antigravity / Codex / Workbuddy)"]
    end

    StagePage --> AvatarEngine
    AvatarEngine --> ShaderSkin
    AvatarEngine --> RiveSkin
    OutputRouter --> StagePage
    OutputRouter --> AvatarEngine

    NativeAudio <--> RealtimeSession
    FrameSampler --> RealtimeSession
    SensorSlot -.-> RealtimeSession

    RealtimeSession <-->|"wss:// 全双工音视频与事件流"| MiniCPM
    RealtimeSession --> OutputRouter
    RealtimeSession <--> AgentBus
    RealtimeSession --> DriftDB

    AgentBus --> NoteGenerator
    NoteGenerator <--> DriftDB
    NoteGenerator <-->|"HTTPS"| CloudLLM
    NotesPage <--> DriftDB
    SettingsPage <--> SecureStore
    SettingsPage <--> DriftDB

    AgentBus -.-> ACPSlot
    ACPSlot -.->|"安全 WebSocket (JSON-RPC 2.0)"| DesktopACP
```

---

## 3. 核心技术链路说明

### 3.1 硬件 AEC 全双工音频链路（防回声核心）

Flutter 社区通用录音插件默认走普通媒体采集，外放时必然产生回声自激。客户端需通过轻量 `MethodChannel` + `EventChannel` 封装双端原生通话音频引擎：

```mermaid
flowchart LR
    Mic["手机麦克风 / 蓝牙麦"] --> NativeAEC["系统硬件 AEC + NS + AGC"]
    SpeakerRef["AI 下行播放音频参考信号"] --> NativeAEC
    NativeAEC -->|"净化的 16kHz PCM 上行流"| WS["semantic-v5 WebSocket"]
    WS -->|"下行音频块 + 打断信号"| AudioPlayer["原生低延迟音频播放队列"]
    AudioPlayer --> RMS["实时振幅 RMS 计算"]
    RMS -->|"60Hz 状态流"| Avatar["驱动光晕/小动物口型"]
```

- **iOS 端**：配置 `AVAudioSession` 为 `.playAndRecord` + `.voiceChat` 模式，底层启用 `VoiceProcessingIO` AudioUnit，并接入 `CallKit` / 后台音频保活。
- **Android 端**：配置 `AudioManager.MODE_IN_COMMUNICATION`，使用 `VOICE_COMMUNICATION` 音源配合硬件 `AcousticEchoCanceler`，通话期间开启前台服务通知（Foreground Service）防杀后台。
- **即时打断（Barge-in）**：当服务端返回用户插话事件或端侧 VAD 判定有效打断时，立即清空本地待播放音频缓冲队列，虚拟形象秒切至“倾听态”。

### 3.2 每日自定义风格笔记生成链路

```mermaid
sequenceDiagram
    participant Trigger as 定时提醒 / 用户手动点击
    participant Bus as 端内 AgentBus
    participant DB as 本地 Drift (SQLite)
    participant LLM as 云端复杂大模型 API

    Trigger->>Bus: 发起 GenerateDailyNote(date, styleId)
    Bus->>DB: 查询当日有效对话流水 + 目标风格 Prompt 模板
    DB-->>Bus: 返回结构化对话摘要素材
    Bus->>LLM: 发送总结请求 (OpenAI 兼容接口, 流式返回)
    LLM-->>Bus: 返回生成的风格化 Markdown 笔记
    Bus->>DB: 写入/更新 daily_notes 表 (保留历史版本或覆盖)
    Bus-->>Trigger: 通知 UI 刷新笔记卡片
```

---

## 4. 本地数据存储模型（SQLite 概要）

使用 `Drift` 管理本地结构化数据，所有用户隐私对话默认仅保存在手机本地：

```mermaid
erDiagram
    CONVERSATIONS ||--o{ MESSAGES : "包含"
    CONVERSATIONS {
        text id PK
        datetime started_at
        datetime ended_at
        text avatar_type
        int duration_sec
    }
    MESSAGES {
        text id PK
        text conversation_id FK
        text role "user | assistant | system_event"
        text transcript
        boolean had_camera_frame
        datetime created_at
    }
    NOTE_STYLES ||--o{ DAILY_NOTES : "应用于"
    NOTE_STYLES {
        text id PK
        text name "温暖来信 | 极简待办 | 散文日记 | 自定义"
        text system_prompt
        boolean is_builtin
    }
    DAILY_NOTES {
        text id PK
        text date_key "YYYY-MM-DD"
        text style_id FK
        text title
        text content_markdown
        boolean is_edited_by_user
        datetime updated_at
    }
```

- **密钥隔离**：MiniCPM-o 5.5 API Key、云端总结模型 API Key 与未来的 ACP 配对凭证不入 SQLite，统一存入 `flutter_secure_storage`（iOS Keychain / Android EncryptedSharedPreferences）。

---

## 5. Phase 2 扩展预留设计

为确保二期无需重构核心框架，初版在 `Core` 层预留两个清晰接口：
1. **`ContextProvider`（上下文提供者接口）**：初版仅挂载 `CameraFrameProvider` 与 `RecentNoteSummaryProvider`；二期直接挂载传感器提供者（步态、位置标签）。
2. **`BackgroundTaskWorker`（后台任务执行器接口）**：初版挂载 `DailyNoteCloudWorker`；二期新增 `RemoteAcpCodingWorker`，通过 JSON-RPC 2.0 对接用户电脑上的 `ACP Bridge`（驱动 `Antigravity`、`Codex`、`DeepSeek Harness`、`Workbuddy` 等），并将审批请求映射为手机端交互卡片。
