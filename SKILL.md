---
name: multimodal-vision
description: Use when the user provides images (png/jpg/webp/tiff), PDFs, or screenshots — as conversation attachments, as file paths, or by asking you to capture the screen — and wants you to read the text, extract content, or understand visual content (UI, code screenshots, documents, photos, diagrams). Gives text-only models multimodal ability via local OCR with an optional OpenAI-compatible vision-API fallback.
---

# Multimodal Vision

deepseek 等纯文本模型无法直接"看"图片。本技能把视觉输入转化为文本，让模型只处理文本也能回答视觉问题。

> `SKILL_DIR` 指本文件（SKILL.md）所在目录；下面所有脚本路径都先用 SKILL_DIR 展开。

## 何时使用

用户提供以下任一输入时使用本技能（一次处理一个文件，多文件逐个处理）：

- 图片：png / jpg / jpeg / webp / tiff
- PDF（含扫描件）
- 截屏请求："截个屏看看"、"帮我看下当前屏幕"、"截图分析"
- 剪贴板图片（已复制但未保存/未粘贴）："看看剪贴板里的图"、"分析剪贴板图片"
- 对话中附加的图片/PDF 附件、或提到/拖入的文件路径

## 工作流

**第 0 步：获取输入路径**

- 附件/路径：确认文件存在；不存在则报错"文件不存在：<路径>"并给出正确用法，不臆造内容
- 截屏请求：运行 `bash "<SKILL_DIR>/scripts/screenshot.sh"`，用返回的路径作为输入
- 剪贴板图片请求：运行 `bash "<SKILL_DIR>/scripts/clipboard.sh"`，用返回的路径作为输入；
  返回 exit 1 表示剪贴板无图片，如实告知用户"剪贴板中未找到图片，请先复制图片再试"

**第 1 步：平台检测**

```bash
source "<SKILL_DIR>/scripts/config.sh"
echo "$MULTIMODAL_PLATFORM $MULTIMODAL_API_ENABLED"
```

- `MULTIMODAL_PLATFORM=macos` → 本地 OCR 可用，走第 2 步
- `MULTIMODAL_PLATFORM` 非 macos（如 windows）→ 本地 OCR 不可用：
  - `MULTIMODAL_API_ENABLED=1` → 跳到第 3 步，纯 API 模式（无本地 OCR，直接调用 API）
  - `MULTIMODAL_API_ENABLED=0` → 明确告知用户："当前系统无内置 OCR，请配置
    环境变量 `MULTIMODAL_API_KEY` 和 `MULTIMODAL_API_BASE_URL`（OpenAI 兼容
    接口），或安装 Windows 自带 OCR 工具"，然后停止

**第 2 步：本地提取（macOS）**

```bash
swift "<SKILL_DIR>/scripts/extract.swift" "<输入路径>"
```

输出为 JSON（stdout）：`type`（image|pdf）、`pages[].blocks[]`（text/x/y/w/h/confidence）、
`pages[].text`（按阅读顺序拼接的文本）。**以 `pages[].text` 的内容为准**向下组织。

**第 3 步：判断是否需要 / 如何调用 API**

- **纯 API 模式**（第 1 步判定非 macOS 且已配置 API）：无本地 OCR 可用，直接调用 API，
  不适用下面的"文字类禁止"规则
- **macOS 本地模式**：仅当满足**全部**条件时才调用 API：
  1. 本地结果缺少用户所需信息（例如要识别图标/物体/照片内容/图表语义，OCR 只给了文字）
  2. `MULTIMODAL_API_ENABLED=1`
- macOS 下，文字类任务（报错截图、文档、论文、代码）**禁止**调 API，本地 OCR 即够

调用方式（两模式相同）：

```bash
bash "<SKILL_DIR>/scripts/vision-api.sh" "<输入路径>" "<用户问题>"
```

调用前用一句话告知用户"将调用外部视觉 API 分析图片，图片会发送到外部服务"。
失败（exit 1/2）时：告知"API 不可用，仅文本提取"；macOS 模式继续用本地结果回答；
纯 API 模式如实说明 API 失败，无法提供视觉内容。

**第 4 步：组织回答（四段式，语言跟随用户，默认中文）**

1. **概览**：这是什么（截图/照片/文档页），一句话
2. **文字内容**：OCR 文本按版面顺序列出；代码截图用代码块保留缩进换行
3. **版面/结构**：有意义才写（UI 元素、表格分区、文档章节）；无意义则省略该段
4. **与问题的关联**：用户带了问题就正面回答；没带问题就总结要点

补充规则：

- 识别噪声标注"（疑似误识）"，绝不编造 OCR 未出现的内容
- OCR 无任何文字时如实说"未识别到文字"，再按第 3 步判断
- 多页 PDF：默认逐页给要点；用户说"摘要/太长"时切换摘要模式（每页一段要点）
- 回答必须基于实际提取结果；不确定就说不确定

## 错误处理

| 情况 | 行为 |
|---|---|
| 文件不存在/无权限 | 报明确错误 + 用法；不臆造内容 |
| 非图片/PDF（如 .txt） | 说明仅支持 png/jpg/jpeg/webp/tiff/pdf，询问用户意图 |
| OCR 无结果 | 如实说明；配置了 API 则按第 3 步尝试 API |
| API 失败/超时 | macOS 模式回退本地结果并说明"API 不可用，仅文本提取"；纯 API 模式如实说明 API 失败，无法提供视觉内容 |
| 截屏失败 | 检查 系统设置>隐私与安全性>屏幕录制 权限并提示用户授权 |
| 剪贴板无图片 | 提示"剪贴板中未找到图片，请先复制图片再试" |
| Windows 且未配置 API | 按第 1 步明确提示配置方法，停止 |

## 隐私

本地 OCR 不联网。调用视觉 API 前必须告知用户图片将发送到外部服务。
