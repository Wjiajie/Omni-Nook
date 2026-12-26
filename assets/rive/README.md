# 可爱小动物 Rive 状态机资产契约

本目录用于存放 Omni-Nook 虚拟形象 B（可爱小动物）的 `.riv` 状态机导出资产。

## 热替换方式

将设计师导出的 Rive 文件命名为 `nook_pet.riv` 并放置于本目录（`assets/rive/nook_pet.riv`），同时在 `app/pubspec.yaml` 中保留 `../assets/rive/` 或同步至 `app/assets/rive/nook_pet.riv`。客户端启动时会自动探测并挂载 Rive 状态机；若尚未提供 `.riv` 二进制资产，客户端将无缝使用内置的高帧率矢量骨骼互动小动物实现。

## 状态机标准输入契约 (`State Machine 1`)

| 输入名称 | 类型 | 取值范围 / 含义 |
| :--- | :--- | :--- |
| `state` | Number | `0`=Idle, `1`=Listening, `2`=Thinking, `3`=Speaking, `4`=Interrupted, `5`=BackgroundWorking |
| `userAudioLevel` | Number | `0.0 ~ 1.0` 用户语音振幅（60fps） |
| `aiAudioLevel` | Number | `0.0 ~ 1.0` AI 下行语音振幅（驱动口型开合，60fps） |
| `isBackgroundWorking` | Boolean | 后台是否正在整理每日笔记（触发羽毛笔/小书本挂件） |
| `tapTrigger` | Trigger | 用户手指轻触形象时触发开心互动微动作 |
