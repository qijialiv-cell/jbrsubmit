# JBR template: write in Overleaf, submit in Word

## The steps
1. **Overleaf:** New Project > Upload Project > choose the zip of this folder. Keep `main.tex` as the main document.
2. Write in the numbered files. Recompile to see the PDF.
3. Download the project as a source zip.
4. **R:** run `jbrsubmit::build_submission("path/to/downloaded.zip")`. Or unzip it, open the `.Rproj` file, open `build.R` and click **Source**.
5. Read the warnings, or `JBR_report.html`. Correct what applies in Overleaf, and repeat. The Word files are in `submission/`.

## The files
| File | What to write there |
|---|---|
| `main.tex` | Title and keywords, at the top |
| `00-abstract.tex` | Abstract, at most 150 words |
| `01-introduction.tex` to `06-conclusion.tex` | One section per file |
| `07-ai-declaration.tex` | Statement on AI tools. Empty the file if not needed. |
| `08-tables.tex`, `09-figures.tex` | Tables and figures, one per page |
| `10-appendix.tex` | Appendix. Empty the file if not needed. |
| `references.bib` | References. APA 7 is applied automatically. |
| `title-page.tex` | Authors, funding, acknowledgments, CRediT, data. Never sent to reviewers. |
| `highlights.tex`, `biographies.tex` | Separate uploads |
| `build.R` | Makes and checks the Word files |

**New section:** add a file such as `04b-study-2.tex`, and add `\input{04b-study-2}` to `main.tex`.

## If you already have a paper in Overleaf
Paste each section into its file, replace `references.bib`, and add your images next to `main.tex`. Put your own `\newcommand` lines at the top of `main.tex`.

## Good to know
- Do not edit the Word file until the very end. Each build overwrites it.
- PDF figures (these need `install.packages("pdftools")`) are turned into 300 dpi PNG files for Word. The PDF is kept for upload.
- TikZ drawings cannot be converted: save them as PDF and include them as images.
- Merged table cells (`\multicolumn`, `\multirow`) are flattened, so check those tables.
- `\citep` and `\citet` work. Avoid `\citeauthor`, which also prints the year in Word.
- Tables and figures all move to the end of the Word file, and the text keeps "[Insert Table 1 about here]". Put `\insertabout{Table~\ref{tab:x}}` where that line should go.
- In Overleaf, write `\begin{table}[H]` and `\begin{figure}[H]` to stop them from floating.
- Use `\tablenote{...}` for notes under a table, and `\appendixnumbering{B}` to start Appendix B.
- A company name with "&" cited in a sentence, such as Johnson & Johnson (2020), appears with "and" in Word. Correct it at the end.
- Also upload the Word file from Elsevier's declarations tool (https://declarations.elsevier.com/) and the author photographs.
