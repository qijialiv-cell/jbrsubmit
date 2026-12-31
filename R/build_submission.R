#' Build the Word files for a JBR submission
#'
#' Converts a LaTeX manuscript into the separate Word files the Journal of
#' Business Research asks for, then checks them against the journal's rules.
#' The conversion follows fixed rules (Pandoc); no AI is involved.
#'
#' @param path The manuscript folder, or the source zip downloaded from
#'   Overleaf. A zip is unpacked into a folder of the same name beside it.
#' @param main Name of the main LaTeX file.
#' @param reference_docx,csl Optional paths to your own Word style file and
#'   citation style. The defaults are JBR's layout and APA 7.
#'
#' @param open_report Open the report in your browser? By default it opens in
#'   RStudio and interactive R when there are warnings. To turn that off for
#'   good, set `options(jbrsubmit.open_report = FALSE)`.
#'
#' @param overwrite When `path` is a zip that was unpacked before, replace the
#'   earlier folder? If you changed anything in it, it is kept as a backup. See
#'   [create_manuscript()].
#'
#' @param check_structure Stop with an explanation when the project does not
#'   have the template's structure? `FALSE` converts it as it is, and parts may
#'   be missing in Word.
#'
#' @param floats Where tables and figures go in Word. `"end"` moves them all
#'   behind the references, one per page, and leaves "\\[Insert Table 1 about
#'   here\\]" in the text. `"in_text"` leaves them where they are in LaTeX.
#'   By default, what the journal asks.
#'   Those in an appendix always stay there.
#'
#' @param template The journal, by its short name. Only `"JBR"` is ready. The
#'   others are under construction: see [journal_templates()].
#'
#' @section Structure:
#' All files are in one folder. `main.tex` joins the numbered section files with
#' `\\input`. These must exist: `main.tex`, `00-abstract.tex`,
#' `01-introduction.tex`, `references.bib` and `title-page.tex`. Otherwise the
#' build stops before anything is changed, and the error lists what to correct
#' in Overleaf.
#'
#' @section Checks:
#' Problems with JBR's rules never stop the build. Each one is given as an R warning, and all
#' results are saved in `JBR_report.html` in the manuscript folder.
#'
#' @return Invisibly, a data frame with one row per check: `status` ("OK",
#'   "WARNING", or "NOTE" for things only you can judge), `topic`, `found`,
#'   `rule` and `fix`. The Word files and numbered figures are written to a
#'   `submission` folder inside the manuscript folder, replacing those of an
#'   earlier build.
#' @export
#' @examples
#' if (rmarkdown::pandoc_available("3.0")) {
#'   paper <- file.path(tempdir(), "my-paper")
#'   create_manuscript(paper)
#'   build_submission(paper)
#' }
build_submission <- function(path = ".", main = "main.tex",
                             reference_docx = NULL, csl = NULL, open_report = NULL,
                             overwrite = getOption("jbrsubmit.overwrite", TRUE),
                             check_structure = TRUE, floats = NULL, template = "JBR") {
  j <- get_journal(template)
  floats <- match.arg(if (is.null(floats)) j$floats else floats, c("end", "in_text"))
  if (!rmarkdown::pandoc_available("3.0"))
    stop("Pandoc 3.0 or later is needed. Update RStudio, or install it from https://pandoc.org.", call. = FALSE)
  reference_docx <- normalizePath(if (is.null(reference_docx)) word_file(j$reference_docx) else reference_docx, mustWork = TRUE)
  csl <- normalizePath(if (is.null(csl)) word_file(j$csl) else csl, winslash = "/", mustWork = TRUE)

  old <- setwd(find_manuscript(path, main, overwrite, check_structure))
  on.exit(setwd(old), add = TRUE)
  out <- "submission"
  dir.create(out, showWarnings = FALSE)
  unlink(list.files(out, "^Figure_[A-Z]?[0-9]+\\.", full.names = TRUE))   # old numbered copies only

  flags <- character()                 # problems met on the way; reported at the end

  # ---- 1. Join main.tex and the section files ----------------------------------
  expand <- function(file) {
    x <- no_comments(read(file))
    for (cmd in unique(find("\\\\(input|include)\\{[^}]+\\}", x))) {
      f <- sub(".*\\{(.*)\\}", "\\1", cmd)
      if (!grepl("\\.tex$", f)) f <- paste0(f, ".tex")
      if (!file.exists(f)) flags <<- c(flags, paste(file, "asks for", f, "but that file is not in the folder"))
      x <- gsub(cmd, if (file.exists(f)) paste0(expand(f), "\n") else "", x, fixed = TRUE)
    }
    x
  }
  tex  <- expand(main)
  hook <- paste0("\\begin{document}\n",
                 "\\renewcommand{\\appendixnumbering}[1]{\\par APPENDIXMARK-#1\\par}\n",
                 "\\renewcommand{\\tablenote}[1]{\\par TABLENOTEMARK #1\\par}\n",
                 "\\renewcommand{\\insertabout}[1]{\\par FLOATMARK #1\\par}\n")
  on.exit(unlink(c("_paper.tex", "_paper.md", "_paper.Rmd", "_checks.txt")), add = TRUE, after = FALSE)
  work <- c(tex = "_paper.tex", md = "_paper.md", rmd = "_paper.Rmd")
  # Pandoc drops \\bibliography{} without a trace, and with it the place of the reference list
  save(gsub("\\\\bibliography\\s*\\{[^}]*\\}", "\\\\printbibliography", sub("\\begin{document}", hook, tex, fixed = TRUE)),
       work[["tex"]])

  # ---- 2. LaTeX to R Markdown --------------------------------------------------
  message("Converting...")
  unlink("_checks.txt")
  rmarkdown::pandoc_convert(
    work[["tex"]], from = "latex+raw_tex", output = work[["md"]], wd = ".",
    to = paste0("markdown-simple_tables-multiline_tables-grid_tables",
                "-fenced_divs-bracketed_spans-implicit_figures+pipe_tables"),
    options = c("--standalone", paste0("--metadata=jbrfloats:", floats), "--wrap=none", "--markdown-headings=atx",
                paste0("--lua-filter=", word_file("tex2rmd.lua"))))
  if (file.exists("_checks.txt")) flags <- c(flags, read("_checks.txt"))
  unlink("_checks.txt")
  meta <- rmarkdown::yaml_front_matter(work[["md"]])
  md   <- read(work[["md"]])
  md   <- md[-seq_len(which(md == "---")[2])]
  md   <- gsub("\\((\\\\@ref\\(eq:[^)]+\\))\\)", "\\1", md)     # avoid ((1))
  md   <- sub("^: +(\\(\\\\#tab:)", "Table: \\1", md)
  md   <- gsub("(?<!\\\\)\\\\\\[", "&#91;", md, perl = TRUE)          # keep [text] in brackets as text
  md   <- gsub("(?<!\\\\)\\\\\\]", "&#93;", md, perl = TRUE)
  if (any(grepl("<table|<img", md)))
    flags <- c(flags, "a complex table was lost: simplify it (no merged cells), then build again")
  if (grepl("\\\\multi(column|row)", tex))
    flags <- c(flags, "merged table cells were flattened: compare those tables with your PDF")
  if (grepl("\\\\citeauthor", tex))
    flags <- c(flags, "\\citeauthor also prints the year in Word: use \\citet{key} instead")
  md <- gsub("\\(\\[(-@[^]]+)\\]\\)", "[\\1]", md)               # (\\citeyear{key}) without ((2020))

  # Images: find each file, and turn PDF figures into 300 dpi PNG for Word
  gp   <- find("(?<=\\\\graphicspath\\{\\{)[^}]+", tex)
  seek <- function(p) {
    try <- as.vector(outer(c("", ".png", ".jpg", ".jpeg", ".pdf"),
                           c("", gp, "figures/", "images/"), function(e, d) paste0(d, p, e)))
    try <- try[file.exists(try) & !dir.exists(try)]
    if (length(try)) try[1] else NA
  }
  img <- grep("^!\\[.*\\]\\([^)]+\\)$", md)
  k <- 0
  for (i in img) {
    p <- sub(".*\\]\\(([^)]+)\\)$", "\\1", md[i]); f <- seek(p)
    if (is.na(f)) { flags <- c(flags, paste("image not found:", p)); next }
    app <- find("(?<=^!\\[Figure )[A-Z]\\.[0-9]+", md[i])
    if (length(app)) name <- sub(".", "", app, fixed = TRUE) else { k <- k + 1; name <- k }
    target <- file.path(out, paste0("Figure_", name, "."))
    file.copy(f, paste0(target, tools::file_ext(f)), overwrite = TRUE)
    if (grepl("\\.pdf$", f, ignore.case = TRUE)) {
      if (!requireNamespace("pdftools", quietly = TRUE)) {
        flags <- c(flags, paste0(f, " is a PDF, which Word cannot show: run install.packages(\"pdftools\"), then build again"))
        next
      }
      suppressWarnings(pdftools::pdf_convert(f, "png", pages = 1, dpi = 300,
                                             filenames = paste0(target, "png"), verbose = FALSE))
      f <- paste0(target, "png")
    }
    md[i] <- sub("\\]\\([^)]+\\)$", paste0("](", f, "){width=100%}"), md[i])
  }

  # ---- 3. R Markdown to Word ---------------------------------------------------
  bib   <- find("(?<=\\\\addbibresource\\{)[^}]+", tex)
  if (!length(bib)) bib <- paste0(sub("\\.bib$", "", trimws(strsplit(find("(?<=\\\\bibliography\\{)[^}]+", tex), ",")[[1]])), ".bib")
  if (length(gone <- bib[!file.exists(bib)])) flags <- c(flags, paste("reference file not found:", paste(gone, collapse = ", ")))
  bib <- bib[file.exists(bib)]
  front <- list(title = meta$title, abstract = meta$abstract, csl = csl, citeproc = FALSE)
  if (length(bib)) front$bibliography <- as.list(bib)
  save(c("---", yaml::as.yaml(front), "---", "", md), work[["rmd"]])
  ms <- file.path(out, "Manuscript_anonymised.docx")
  rmarkdown::render(work[["rmd"]], quiet = TRUE, envir = new.env(parent = globalenv()),
    output_file = basename(ms), output_dir = out,
    output_format = bookdown::word_document2(
      reference_docx = reference_docx, number_sections = TRUE, global_numbering = TRUE,
      pandoc_args = c("--citeproc", paste0("--lua-filter=", word_file("jbr.lua")))))
  unlink(work)

  extra <- list(c("title-page", "Title_page"), c("highlights", "Highlights"), c("biographies", "Biographies"))
  for (f in extra) if (file.exists(paste0(f[1], ".tex")))
    rmarkdown::pandoc_convert(
      paste0(f[1], ".tex"), from = "latex", to = "docx", wd = ".",
      output = file.path(out, paste0(f[2], ".docx")),
      options = c(paste0("--reference-doc=", reference_docx),
                  if (f[1] == "title-page") c("--metadata", paste0("title=", meta$title),
                                              paste0("--lua-filter=", word_file("title-page.lua")))))

  # ---- 4. Checks ---------------------------------------------------------------
  e    <- new_checks()
  all  <- docx_text(ms)
  src  <- paste(md, collapse = "\n")
  body <- sub("(?s)^.*?\\\\begin\\{document\\}", "", tex, perl = TRUE)
  n    <- function(p, x) length(find(p, x))
  for (x in flags) e$add("Conversion", FALSE, x, fix = "Correct this in the LaTeX file, or add the missing part in Word")
  same <- function(what, a, b) e$add("Conversion", a == b, sprintf("%s: %d in LaTeX, %d in Word", what, a, b),
                                     fix = "Compare the Word file with your PDF")
  same("Headings", n("\\\\(sub)*section\\*?\\{", body), n("(?m)^#{1,6} (?!References \\{-\\})", src))
  same("Tables", n("\\\\begin\\{(tabular|longtable)", body), n("(?m)^\\|[ :|]*-[ :|-]*\\|$", src))
  same("Images", n("\\\\includegraphics", body), length(img))
  same("Labelled equations", n("(?s)\\\\label\\{eq", body), n("\\(\\\\#eq:|\\\\qquad \\\\text\\{\\([A-Z]\\.", src))
  same("Footnotes", n("\\\\footnote\\{", body), n("(?m)^\\[\\^[^]]+\\]:", src))
  cites <- find("\\\\[a-zA-Z]*cite[a-zA-Z]*\\*?(\\[[^]]*\\])*\\{[^}]+\\}", body)
  cites <- unique(trimws(unlist(strsplit(sub(".*\\{(.*)\\}", "\\1", cites), ","))))
  gone  <- cites[!vapply(cites, function(k) grepl(paste0("@", k), src, fixed = TRUE) ||
                                            grepl(paste0("@{", k, "}"), src, fixed = TRUE), TRUE)]
  e$add("Conversion", !length(gone), if (length(gone)) paste("Citations lost:", paste(gone, collapse = ", "))
        else sprintf("Citations: all %d cited works", length(cites)), fix = "Use \\citep or \\citet for these")
  keys  <- trimws(sub("@\\w+\\s*\\{\\s*", "", find("@\\w+\\s*\\{[^,\n]+", paste(unlist(lapply(bib, read)), collapse = "\n")), perl = TRUE))
  gone  <- setdiff(cites, keys)
  e$add("References", !length(gone), if (length(gone)) paste("Not in the .bib file:", paste(gone, collapse = ", "))
        else "Every cited work is in the .bib file", "Every cited work must be in the reference list", "Add them to the .bib file")

  inside <- function(f) sub("(?s)^.*?\\\\begin\\{document\\}", "", no_comments(read(f)), perl = TRUE)
  kw <- sub("^\\*\\*Keywords:\\*\\* *", "", grep("^\\*\\*Keywords:\\*\\*", md, value = TRUE))
  hl <- if (file.exists("highlights.tex"))
    trimws(sub("^\\s*\\\\item\\s*", "", grep("^\\s*\\\\item", strsplit(inside("highlights.tex"), "\n")[[1]], value = TRUE)))
  ids <- NULL
  if (file.exists("title-page.tex")) {
    tp   <- inside("title-page.tex")
    arg  <- function(cmd, i) {
      x <- find(paste0("\\\\", cmd, "(\\{[^}]*\\})+"), tp)
      vapply(strsplit(sub("^[^{]*\\{", "", sub("\\}$", "", x)), "}{", fixed = TRUE), `[`, "", i)
    }
    if (length(arg("authorname", 1)))
      ids <- clean_ids(arg("authorname", 1), arg("affiliation", 2), arg("corresponding", 3))
  }
  check_rules(e, j = j, p = list(
    title = meta$title, abstract = meta$abstract, docx = ms, text = all, ids = ids, highlights = hl,
    keywords = if (length(kw)) strsplit(kw[1], "[;,]")[[1]],
    bios = if (file.exists("biographies.tex")) count_bios(gsub("\\\\textbf\\{([^}]*)\\}", "**\\1**", inside("biographies.tex"))),
    pictures = list.files(out, "^Figure_", full.names = TRUE)))
  finish_checks(e, getwd(), normalizePath(out), j, open_report)
}

# Small helpers ----------------------------------------------------------------

word_file <- function(f) system.file("word-format", f, package = "jbrsubmit", mustWork = TRUE)
count_words <- function(x) length(grep("[[:alnum:]]", strsplit(paste(x, collapse = " "), "[[:space:]]+")[[1]]))
docx_text <- function(docx) {
  tmp <- tempfile(fileext = ".txt")
  on.exit(unlink(tmp))
  # "from" is needed: with a space in the path, Windows passes a short name ending in .DOC
  rmarkdown::pandoc_convert(normalizePath(docx), from = "docx", to = "plain", output = tmp, options = c("--wrap=none", "--quiet"))
  # Pandoc versions write captions differently, once or twice: keep each one once
  x <- read(tmp)
  cap <- "(Table|Figure) ([A-Z]\\.)?[0-9]+: "
  x <- sub(paste0("^ *: (", cap, ".*)$"), "\\1", x)
  x <- sub(paste0("^\\[(", cap, ".*)\\]$"), "\\1", x)
  x <- x[!(grepl(paste0("^", cap), x) & duplicated(x))]
  # "[Insert Table 1 about here]" is no text and no mention of the table
  x <- x[!grepl("^\\s*\\[Insert (Table|Figure) [A-Z0-9.]+ about here\\]$", x)]
  paste(x, collapse = "\n")
}

# Names, first two parts of each address, and email: what reviewers must not see
clean_ids <- function(names, addresses, email) {
  ids <- unique(c(names, unlist(lapply(strsplit(as.character(addresses), ","), function(a) trimws(a[1:2]))), email))
  ids[!is.na(ids) & nzchar(ids)]
}
# Words in each biography: a paragraph that starts with a name in bold
count_bios <- function(text) {
  x <- strsplit(text, "\n[[:space:]]*\n")[[1]]
  x <- x[grepl("^\\s*\\*\\*", x)]
  k <- vapply(x, count_words, 0L)
  names(k) <- sub("(?s)^\\s*\\*\\*(.*?)\\*\\*.*", "\\1", x, perl = TRUE)
  k
}

read <- function(f) readLines(f, encoding = "UTF-8", warn = FALSE)
save <- function(x, f) writeLines(enc2utf8(x), f, useBytes = TRUE)
find <- function(p, x) regmatches(x, gregexpr(p, x, perl = TRUE))[[1]]
no_comments <- function(x) paste(sub("(?<!\\\\)%.*$", "", x, perl = TRUE), collapse = "\n")

# Returns the folder that holds the main file, unpacking an Overleaf zip first
find_manuscript <- function(path, main, overwrite = TRUE, check_structure = TRUE) {
  if (!file.exists(path)) stop("Not found: ", path, call. = FALSE)
  if (grepl("\\.zip$", path, ignore.case = TRUE)) {
    dir <- sub("\\.zip$", "", path, ignore.case = TRUE)
    # Look at the project before touching an earlier version of it
    look <- tempfile("project")
    on.exit(unlink(look, recursive = TRUE))
    utils::unzip(path, exdir = look)
    if (check_structure) check_project(look, main)
    # The Word files and the report are made again, so they do not count as changes
    replace_folder(dir, overwrite, function(d) length(Sys.glob(file.path(d, c("", "*"), main))) > 0,
                   ignore = "(^|/)(submission/|figures/Figure_|[A-Z]+_report\\.html$)")
    utils::unzip(path, exdir = dir)
    write_record(dir)
    path <- dir
  } else if (check_structure) check_project(path, main)
  here <- c(path, list.dirs(path, recursive = FALSE))
  here <- here[file.exists(file.path(here, main))]
  if (!length(here)) stop("No ", main, " in ", path, call. = FALSE)
  normalizePath(here[1])
}
