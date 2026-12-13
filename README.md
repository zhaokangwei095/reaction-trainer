# Reaction Trainer（反应训练）

为 Rokid Glasses 打造的视觉反应训练小游戏，采用单色绿（monochrome-green）界面风格。

## 玩法

- 靶标会从屏幕上下边缘飞向画面中央的“击打区”，每个靶标带方向标记（▲ 向上 / ▼ 向下）。
- 靶标进入击打区时，按下与之匹配的方向键完成击打。
- `↑` 方向键击打向上靶标；`↓` 方向键击打向下靶标；`Enter` 开始 / 重新开始；`Backspace` 返回（由运行时处理）。

## 计分

- PERFECT（方向正确，距击打区中心约 ±40px）：`score += 100 × 连击倍率`，连击 +1。
- GOOD（方向正确，约 ±40–80px）：`score += 100`，连击归零。
- WRONG（方向按错且靶标在窗口内）：生命 -1，连击归零。
- MISS（靶标越过击打区）：生命 -1，连击归零。
- 共 3 条生命，归零即结束；难度随游戏时长与连击提升（靶标更快、出现更频繁，每 15 秒升 1 级）。

## 项目结构

```
reaction-trainer/
├── app.json
├── AGENTS.md
└── pages/
    └── game/
        └── game.ink
```

- `app.json`：声明单页 `pages/game/game` 与窗口配置（自定义导航、黑色背景、标题 Reaction Trainer）。
- `pages/game/game.ink`：单文件页面（`<script def>` 配置、`<script setup>` 逻辑、`<page>` 结构、`<style>` 样式）。
- `AGENTS.md`：智能体身份与能力说明。

## 技术要点

- Canvas 2D：`wx.createCanvasContext('gameCanvas')` + `requestAnimationFrame` 渲染循环，`flush()` 提交绘制。
- HUD 与覆盖层（开始/倒计时/结算）使用模板 + `setData` 绑定。
- 击打反馈分层：涟漪、粒子火花、浮动判定文字、语音短音效（`speechSynthesis.speak`）。
- 单色绿设计令牌：主色 `#40ff5e`，透明黑底。
- 无需任何敏感权限（不使用摄像头 / 麦克风 / 定位）。

## 在 AIUI Studio 中使用（从 GitHub 导入）

1. 在 GitHub 新建仓库，将本目录（`reaction-trainer/` 的内容，即 `app.json`、`AGENTS.md`、`pages/`）作为仓库根目录推送。
2. 打开 AIUI Studio，选择从 GitHub 导入智能体，授权并选择该仓库与分支。
3. 导入后进入「真机调试」补充智能体名称 / 应用类别 / 意图描述并打包 AIX；随后在「提审」补充功能介绍 / 开场白 / 更新日志与预览素材。
