# EchoesOfYesterday —— Godot 工程说明

《昨日回声》Godot 工程。源码包含三章主线和三关尾声，共十一关，统一采用冷色工业实验室美术。

## 快速开始

1. 用 Godot 4.7.2 打开本目录的 `project.godot`。
2. 按 F5 从第一关 `scenes/levels/Level_01.tscn` 开始游戏。
3. 通关后按任意键进入下一关。第八关完成后进入关卡选择并解锁尾声，进度保存在 `user://save.json`。

## 目录速览

| 目录 | 内容 |
| --- | --- |
| `scenes/levels/` | `Level_01.tscn` 至 `Level_11.tscn` |
| `scenes/{player,echo,mechanisms,ui}/` | 玩家、回声、机关、UI 场景 |
| `scripts/` | `core/` 包含 GameEvents 和 AudioManager，`save/` 包含 SaveManager |
| `assets/environment/lab/` | 全关卡共用的墙面、地板、机关与区域贴图 |
| `tools/` | 构建与测试脚本(关卡构建/冒烟/回归/泄漏探针) |
| `export_presets.cfg` | Windows 导出配置(嵌入 PCK 单文件) |

## 开发规范

开发规范见[项目专属技能](../.agents/skills/echoes-of-yesterday-dev/SKILL.md)和[设计文档](../docs/)。

各关的构建入口为 `tools/build_level_01.gd` 至 `tools/build_level_08.gd`，共用环境美术由 `tools/lab_visuals.gd` 接入。改动贴图或关卡后，从本目录导入资源。以下命令会重建第七关并验证通关路线。

```bash
godot --headless --path . --import
timeout 90 godot --headless --path . -s tools/build_level_07.gd
timeout 600 godot --path . -s tools/smoke_level07.gd
```

GitHub CI 运行 14 套检查，包括四套回归、主线八关冒烟、覆盖整段尾声的一套冒烟，以及第 7 关密封审计。尾声三关由 `tools/build_epilogue.gd` 生成。回归和冒烟使用窗口模式。
