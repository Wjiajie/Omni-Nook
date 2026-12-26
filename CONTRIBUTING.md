# 多人协作规范 (Contributing Guide)

本仓库采用**文档先行、分支隔离、PR 合并**的轻量协作流程，适用于产品、UI/动效设计师与客户端工程师共同维护。

---

## 1. 分支模型

- `main`：稳定主干分支，保持文档与后续主干工程随时可读、可用，**禁止直接强制推送（Force Push）**。
- 功能/文档分支按前缀命名，完成后通过 Pull Request 合入 `main`：
  - `docs/<topic>`：产品定义、架构、UI/UX 文档新增或修订（如 `docs/avatar-states`）
  - `design/<topic>`：虚拟形象 Rive 状态机文件、Shader 预览或设计资源更新
  - `feat/<topic>`：后续客户端功能开发（如 `feat/hardware-aec`）
  - `fix/<topic>`：问题修复

---

## 2. 仓库目录规划（预留结构）

```text
Omni-Nook/
├── docs/                  # 核心规划与设计文档（单一事实来源 Single Source of Truth）
├── assets/                # [后续预留] 跨端共享设计资产
│   ├── shaders/           # 抽象流动光晕 GLSL Fragment Shaders
│   └── rive/              # 可爱小动物 Rive (.riv) 状态机源文件与导出资产
├── app/                   # [后续预留] Flutter 移动端工程主目录 (iOS & Android)
└── bridge/                # [Phase 2 预留] 电脑端 ACP Bridge 伴侣服务（或独立子仓库）
```

---

## 3. 文档与设计变更约定

1. **架构与边界变更先改文档**：若涉及 MVP 范围增减、虚拟形象状态机输入参数变更或本地数据库结构调整，先更新 `docs/` 对应文档并通过 PR 对齐。
2. **图表优先**：新增流程或状态流转尽量使用 GitHub 原生支持的 `mermaid` 代码块表达，避免仅上传无法编辑的静态截图。
3. **严禁提交密钥**：任何模型平台的 API Key（如 ModelBest、OpenAI 等）严禁写入文档或代码仓库。

---

## 4. Commit Message 建议格式

采用简洁语义化前缀：
- `docs: 更新每日笔记风格预设表`
- `design: 新增小动物倾听态 Rive 状态说明`
- `feat: 实现端内 AgentBus 事件分发`
- `fix: 修复蓝牙耳机切换时音频路由回退问题`
