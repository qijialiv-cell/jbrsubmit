# jbrsubmit

**English** | [简体中文](README.zh-CN.md)

Write your paper in Overleaf. Submit clean Word files to the *Journal of Business Research* (JBR).

## Why this package?

Many of us write in Overleaf. For business journals, though, LaTeX is often not the easiest way to submit:

- JBR accepts both LaTeX and Word, but making LaTeX fit a journal's requirements can take hours of debugging.
- Many co-authors and reviewers in business are more used to Word.
- The common shortcut, opening the Overleaf PDF in Word, often breaks equations, tables, citations and layout.

`jbrsubmit` keeps Overleaf for writing and uses R Markdown as a **guardrail** in between. It converts your LaTeX source, not the PDF, by fixed rules, and tells you what did not come across.

```mermaid
flowchart TB
    subgraph A["Scenario A: the shortcut"]
        direction LR
        A1["Overleaf"] --> A2["PDF"] --> A3["Open in Word"] --> A4["Broken equations, tables,<br/>citations and layout"]
    end
    subgraph B["Scenario B: jbrsubmit"]
        direction LR
        B1["Overleaf"] --> B2["Download<br/>source zip"] --> B3["R Markdown<br/>+ Pandoc"] --> B4["Word files<br/>for JBR"]
        B3 --> B5["Report with<br/>warnings"]
        B5 -. "improve" .-> B1
    end
    A ~~~ B
    style A4 fill:#fde2e2,stroke:#b00020,color:#222
    style B4 fill:#dff3e4,stroke:#1b6e3c,color:#222
    style B5 fill:#fff3d6,stroke:#8a5a00,color:#222
```

## What you get

- **A flat template.** One folder, one file per section (`01-introduction.tex`, `02-theory.tex`, ...), with APA 7 citations.
- **No floating tables or figures.** Wherever you put them in Overleaf, they go to the end of the Word file, one per page. The text keeps "[Insert Table 1 about here]".
- **Separate Word files.** Anonymised manuscript, title page, highlights, biographies and numbered figures.
- **An automatic report.** `JBR_report.html` compares your paper with JBR's guide: abstract, keywords, length, highlights, author names and references. Problems are warnings, not errors, so you decide what to change.
- **Easy to use with AI assistants.** Everything is plain text on your own computer, so tools such as Claude Code or GitHub Copilot can read the whole project, edit it and run the checks again. That is harder to do inside an online editor. JBR asks you to declare such use, and the template has a section for it.

## Install

You need [R](https://cran.r-project.org) and a recent [RStudio](https://posit.co/download/rstudio-desktop/).

```r
install.packages("remotes")
remotes::install_github("qijialiv-cell/jbrsubmit")
```

## Use

### Way 1: Overleaf

```r
library(jbrsubmit)

# 1. Create the template and a zip for Overleaf
create_manuscript("my-paper", overleaf_zip = TRUE)

# 2. In Overleaf: New Project > Upload Project > my-paper.zip, then write

# 3. Download the source zip from Overleaf, then make the Word files
build_submission("path/to/downloaded.zip")
```

The Word files are in the `submission` folder.

**Your Overleaf project must keep the template's structure:** all files in one folder, with `main.tex`, `00-abstract.tex`, `01-introduction.tex`, `references.bib`, `title-page.tex` and numbered section files. Otherwise the package stops and lists what to correct in Overleaf.

### Way 2: R Markdown only

In RStudio, choose **File > New File > R Markdown > From Template > JBR manuscript (Word)**. Write, then press **Knit**.

Need a reminder? Run `jbr_help()`.

### Journals

Choose the journal with `template`. JBR is the default:

```r
create_manuscript("my-paper", overleaf_zip = TRUE, template = "JBR")
build_submission("path/to/downloaded.zip", template = "JBR")
```

| `template` | Journal | Status |
|---|---|---|
| `"JBR"` | Journal of Business Research | Ready |
| `"JACR"` | Journal of the Association for Consumer Research | Under construction |
| `"JM"` | Journal of Marketing | Under construction |
| `"IJRM"` | International Journal of Research in Marketing | Under construction |

## What's new

| Version | Main changes |
|---|---|
| **0.4.0** | Tables and figures move to the end of the Word file. New `template` argument for more journals. |
| **0.3.0** | Checks the project structure first and says what to correct in Overleaf. Running a command again replaces the earlier version, with a backup if you had changed it. |
| **0.1.2** | Fixes an error on Windows with spaces in file or folder names. |
| **0.1.1** | Fixes numbered equations with recent versions of Pandoc. |
| **0.1.0** | First version. |

Details are in [Releases](https://github.com/qijialiv-cell/jbrsubmit/releases) and [NEWS.md](NEWS.md). Found a problem? [Open an issue](https://github.com/qijialiv-cell/jbrsubmit/issues).

## Good to know

- Running the same command again replaces the earlier version. If you had changed it, it is kept as a `-backup-` copy.
- Read the Word file before you submit. No conversion is perfect: merged table cells are flattened, and TikZ drawings must be saved as PDF first.
- PDF figures need `install.packages("pdftools")`.
- The page count is an estimate. Check it in Word.
- The rules follow JBR's guide as of December 2026. Check the [current guide](https://www.sciencedirect.com/journal/journal-of-business-research/publish/guide-for-authors).

## Licence

MIT. The bundled APA style is from the [Citation Style Language project](https://github.com/citation-style-language/styles) (CC BY-SA 3.0). This package is independent and is not affiliated with or endorsed by the journal or Elsevier.
