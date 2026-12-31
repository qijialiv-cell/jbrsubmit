# jbrsubmit

[English](README.md) | **简体中文**

用 Overleaf 写论文，向 *Journal of Business Research*（JBR）提交规范的 Word 文件。

## 为什么需要这个包？

很多人习惯用 Overleaf 写论文。但对商科期刊来说，直接用 LaTeX 投稿往往并不省事：

- JBR 同时接受 LaTeX 和 Word，但要让 LaTeX 符合期刊要求，常常得花好几个小时调试。
- 商科领域的许多合作者和审稿人更熟悉 Word。
- 常见的捷径是用 Word 打开 Overleaf 导出的 PDF，但公式、表格、引用和版式经常会出错。

`jbrsubmit` 让你继续用 Overleaf 写作，并在中间加入 R Markdown 作为**护栏**。它按固定规则转换 LaTeX 源文件，而不是 PDF，并告诉你哪些内容没有转换成功。

```mermaid
flowchart TB
    subgraph A["方案 A：常见捷径"]
        direction LR
        A1["Overleaf"] --> A2["PDF"] --> A3["用 Word 打开"] --> A4["公式、表格、引用<br/>和版式出错"]
    end
    subgraph B["方案 B：jbrsubmit"]
        direction LR
        B1["Overleaf"] --> B2["下载<br/>源文件 zip"] --> B3["R Markdown<br/>+ Pandoc"] --> B4["符合 JBR 要求的<br/>Word 文件"]
        B3 --> B5["检查报告<br/>和警告"]
        B5 -. "修改" .-> B1
    end
    A ~~~ B
    style A4 fill:#fde2e2,stroke:#b00020,color:#222
    style B4 fill:#dff3e4,stroke:#1b6e3c,color:#222
    style B5 fill:#fff3d6,stroke:#8a5a00,color:#222
```

## 你会得到什么

- **扁平的模板结构。** 所有文件都在一个文件夹里，每个章节一个文件（`01-introduction.tex`、`02-theory.tex` 等），默认使用 APA 第 7 版引用格式。
- **表格和图片不再乱跑。** 不管你在 Overleaf 里把它们放在哪里，在 Word 中都会统一移到文末，每页一个；正文中保留 “[Insert Table 1 about here]” 标记。
- **分开的 Word 文件。** 匿名稿件、标题页、研究亮点、作者简介，以及编好号的图片。
- **自动生成的报告。** `JBR_report.html` 会对照 JBR 的投稿指南，检查摘要、关键词、篇幅、研究亮点、作者信息和参考文献。发现的问题只是警告，不是报错，改不改由你决定。
- **方便配合 AI 助手使用。** 所有内容都是你电脑上的纯文本，Claude Code、GitHub Copilot 等工具可以读取整个项目、修改内容并重新检查，这在在线编辑器里较难做到。JBR 要求声明此类使用，模板中已有相应章节。

## 安装

你需要先安装 [R](https://cran.r-project.org) 和较新版本的 [RStudio](https://posit.co/download/rstudio-desktop/)。

```r
install.packages("remotes")
remotes::install_github("qijialiv-cell/jbrsubmit")
```

## 使用方法

### 方法一：Overleaf

```r
library(jbrsubmit)

# 1. 创建模板，并生成可上传到 Overleaf 的 zip
create_manuscript("my-paper", overleaf_zip = TRUE)

# 2. 在 Overleaf 中选择 New Project > Upload Project，上传 my-paper.zip，然后写作

# 3. 从 Overleaf 下载源文件 zip，再生成 Word 文件
build_submission("path/to/downloaded.zip")
```

生成的 Word 文件在 `submission` 文件夹中。

**你的 Overleaf 项目必须保持模板的结构：** 所有文件放在同一个文件夹中，包含 `main.tex`、`00-abstract.tex`、`01-introduction.tex`、`references.bib`、`title-page.tex`，各章节文件按编号命名。否则程序会停止，并列出需要在 Overleaf 中修改的地方。

### 方法二：只用 R Markdown

在 RStudio 中选择 **File > New File > R Markdown > From Template > JBR manuscript (Word)**，写好后点击 **Knit**。

忘记步骤时，运行 `jbr_help()` 即可查看。

### 期刊模板

用 `template` 参数选择期刊，默认是 JBR：

```r
create_manuscript("my-paper", overleaf_zip = TRUE, template = "JBR")
build_submission("path/to/downloaded.zip", template = "JBR")
```

| `template` | 期刊 | 状态 |
|---|---|---|
| `"JBR"` | Journal of Business Research | 可用 |
| `"JACR"` | Journal of the Association for Consumer Research | 开发中 |
| `"JM"` | Journal of Marketing | 开发中 |
| `"IJRM"` | International Journal of Research in Marketing | 开发中 |

## 更新记录

| 版本 | 主要更新 |
|---|---|
| **0.4.0** | 表格和图片统一移到 Word 文末；新增 `template` 参数，为支持更多期刊做准备。 |
| **0.3.0** | 先检查项目结构，并说明要在 Overleaf 中修改什么；重复运行会替换旧版本，改过的旧版本会自动备份。 |
| **0.1.2** | 修复 Windows 上文件名或文件夹名含空格时的错误。 |
| **0.1.1** | 修复新版 Pandoc 下带编号公式的转换错误。 |
| **0.1.0** | 首个版本。 |

详细内容见 [Releases](https://github.com/qijialiv-cell/jbrsubmit/releases) 和 [NEWS.md](NEWS.md)。发现问题？欢迎[提交 issue](https://github.com/qijialiv-cell/jbrsubmit/issues)。

## 注意事项

- 再次运行同一命令会替换旧版本。如果你修改过旧版本，它会以 `-backup-` 副本的形式保留。
- 提交前请通读 Word 文件。任何转换都不可能完美：合并的单元格会被拆开，TikZ 图需要先另存为 PDF。
- 使用 PDF 图片时，需要先运行 `install.packages("pdftools")`。
- 页数是估算值，请在 Word 中确认。
- 检查规则依据 2026 年 12 月的 JBR 投稿指南，请以[最新指南](https://www.sciencedirect.com/journal/journal-of-business-research/publish/guide-for-authors)为准。

## 许可证

MIT。内置的 APA 样式来自 [Citation Style Language 项目](https://github.com/citation-style-language/styles)（CC BY-SA 3.0）。本包为独立项目，与该期刊及 Elsevier 无隶属关系，也未获其认可。
