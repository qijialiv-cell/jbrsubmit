new_paper <- function(...) {
  p <- tempfile("paper")
  suppressMessages(capture.output(create_manuscript(p, ...)))
  p
}
build <- function(...) suppressWarnings(suppressMessages(build_submission(...)))
add   <- function(p, file, text) cat(text, file = file.path(p, file), append = TRUE)
word  <- function(p) {
  f <- tempfile(fileext = ".txt")
  rmarkdown::pandoc_convert(normalizePath(file.path(p, "submission", "Manuscript_anonymised.docx")), from = "docx",
                            to = "plain", output = f, options = c("--wrap=none", "--quiet"))
  gsub("\u00a0", " ", paste(readLines(f, encoding = "UTF-8"), collapse = "\n"))   # non-breaking spaces
}

test_that("a new manuscript is created and nothing is overwritten", {
  p <- new_paper()
  expect_true(all(file.exists(file.path(p, c("main.tex", "01-introduction.tex", "references.bib", "build.R")))))
  expect_length(list.files(p, "\\.Rproj$"), 1)
  expect_error(create_manuscript(p, overwrite = FALSE), "already exists")
})

test_that("the untouched template builds with nothing to fix", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper()
  wd <- getwd()
  r <- build(p)
  expect_false("WARNING" %in% r$status)
  expect_setequal(list.files(file.path(p, "submission")),
                  c("Manuscript_anonymised.docx", "Title_page.docx", "Highlights.docx",
                    "Biographies.docx", "Figure_1.png"))
  expect_length(list.files(p, "^_"), 0)
  expect_equal(getwd(), wd)
  txt <- word(p)
  expect_match(txt, "Fornell and Larcker (1981) propose", fixed = TRUE)
  expect_match(txt, "Table A.1 in Appendix A", fixed = TRUE)
  expect_match(txt, "Equation (1) shows", fixed = TRUE)
  read <- docx_text(file.path(p, "submission", "Manuscript_anonymised.docx"))
  for (x in c("Table 1: ", "Figure 1: ", "Table A.1: "))
    expect_length(gregexpr(paste0("(?m)^", x), read, perl = TRUE)[[1]], 1)
})

test_that("an Overleaf zip can be built directly", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper(overleaf_zip = TRUE)
  unlink(p, recursive = TRUE)
  expect_false("WARNING" %in% build(paste0(p, ".zip"))$status)
  expect_true(file.exists(file.path(p, "submission", "Manuscript_anonymised.docx")))
  expect_error(build_submission(paste0(p, ".zip"), overwrite = FALSE), "already exists")
})

test_that("problems are reported", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper()
  add(p, "03-method.tex", paste("\n\\mystery{lost} \\ref{tab:nothing} by First Author \\citep{ghost2020}",
                                "\\begin{tikzpicture}\\draw (0,0) -- (1,1);\\end{tikzpicture}"))
  add(p, "00-abstract.tex", paste(rep("word", 150), collapse = " "))
  fix <- build(p)
  fix <- paste(paste(fix$topic, fix$found)[fix$status == "WARNING"], collapse = "\n")
  for (x in c("mystery", "tab:nothing", "First Author", "ghost2020", "tikzpicture", "Abstract"))
    expect_match(fix, x, fixed = TRUE)
})

test_that("PDF figures are converted for Word", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  skip_if_not_installed("pdftools")
  p <- new_paper()
  grDevices::pdf(file.path(p, "vector.pdf")); graphics::plot(1); grDevices::dev.off()
  add(p, "09-figures.tex", "\n\\begin{figure}\\includegraphics{vector}\\caption{V.}\\label{fig:v}\\end{figure}\n")
  add(p, "04-results.tex", "\nSee \\autoref{fig:v}.\n")
  expect_false("WARNING" %in% build(p)$status)
  expect_true(all(file.exists(file.path(p, "submission", c("Figure_2.pdf", "Figure_2.png")))))
  expect_match(word(p), "See Figure 2.", fixed = TRUE)
})

knit <- function(file) {               # like RStudio's Knit button: run in the file's folder
  old <- setwd(dirname(file)); on.exit(setwd(old))
  said <- character()
  suppressMessages(withCallingHandlers(
    rmarkdown::render(basename(file), quiet = TRUE, envir = new.env()),
    warning = function(w) { said <<- c(said, conditionMessage(w)); invokeRestart("muffleWarning") }))
  paste(said, collapse = "\n")
}
draft <- function(name = "paper") {
  d <- tempfile("rmd"); dir.create(d)
  rmarkdown::draft(file.path(d, paste0(name, ".Rmd")), "jbr-manuscript", "jbrsubmit", edit = FALSE)
  file.path(d, name, paste0(name, ".Rmd"))
}

test_that("the R Markdown template knits without warnings", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  f <- draft()
  expect_equal(knit(f), "")
  expect_true(all(file.exists(file.path(dirname(f), c("JBR_report.html", "figures/Figure_1.png", "figures/Figure_1.pdf")))))
  txt <- gsub("\u00a0", " ", docx_text(sub("Rmd$", "docx", f)))
  expect_match(txt, "Fornell and Larcker (1981) propose", fixed = TRUE)
  expect_match(txt, "Table 1 reports", fixed = TRUE)
  expect_equal(lengths(regmatches(txt, gregexpr("Fornell, C., & Larcker", txt))), 1)
  for (x in c("title-page", "highlights", "biographies")) {
    knit(file.path(dirname(f), paste0(x, ".Rmd")))
    expect_true(file.exists(file.path(dirname(f), paste0(x, ".docx"))))
  }
})

test_that("Knit warns about problems but still makes the Word file", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  f <- draft()
  x <- readLines(f)
  x <- sub("^Table \\\\@ref\\(tab:descriptives\\) reports", "First Author [@ghost2020] reports", x)
  x <- sub("^keywords: .*", "keywords: [trust, love and hate]", x)
  writeLines(x, f)
  add(dirname(f), "highlights.Rmd", paste0("\n- ", strrep("long ", 20), "\n"))
  add(dirname(f), "biographies.Rmd", paste0("\n\n**Long Bio** ", strrep("word ", 120), "\n"))
  msg <- knit(f)
  for (p in c("Found in the manuscript: First Author", "Never mentioned: Table 1", "Not in the .bib file: ghost2020",
              "99 characters", "2 keywords", "Add at least 2", "love and hate", "Long Bio: 122 words"))
    expect_match(msg, p, fixed = TRUE)
  expect_true(file.exists(sub("Rmd$", "docx", f)))
})

test_that("a file name with a space works", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  f <- draft("my paper")
  expect_equal(knit(f), "")
  expect_true(all(file.exists(file.path(dirname(f), c("my-paper.docx", "JBR_report.html", "figures/Figure_1.png")))))
})

test_that("each broken rule gives an R warning, and a report is written", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper()
  m <- readLines(file.path(p, "main.tex"))
  m <- sub("(\\\\newcommand\\{\\\\paperkeywords\\}).*", "\\1{a; b; c; d; e; f; g; h}", m)
  writeLines(m, file.path(p, "main.tex"))
  add(p, "00-abstract.tex", strrep("word ", 150))
  add(p, "02-theory.tex", strrep(paste0("\n\n", strrep("Lorem ipsum dolor sit amet. ", 60)), 60))
  unlink(file.path(p, c("references.bib", "06-conclusion.tex")))
  got <- testthat::capture_warnings(suppressMessages(build_submission(p, check_structure = FALSE)))
  for (x in c("Abstract: 209 words", "At most 150 words", "Keywords: 8 keywords", "Remove at least 2", "Length: pages",
              "Length: words", "reference file not found", "06-conclusion.tex"))
    expect_true(any(grepl(x, got, fixed = TRUE)), label = x)
  expect_true(file.exists(file.path(p, "submission", "Manuscript_anonymised.docx")))
  expect_match(paste(readLines(file.path(p, "JBR_report.html")), collapse = "\n"), "209 words", fixed = TRUE)
})

test_that("the guide is shown", {
  expect_message(jbr_help(), "create_manuscript")
  expect_message(.onAttach(), "jbr_help", class = "packageStartupMessage")
})

test_that("numbered equations of each kind are converted", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper()
  add(p, "04-results.tex", paste(
    "\n\\begin{align}\na &= b \\\\\nc &= d \\label{eq:al}\n\\end{align}\nSee \\eqref{eq:al}.",
    "\n\\begin{equation}\n\\begin{aligned}\ne &= f \\\\\ng &= h\n\\end{aligned}\n\\label{eq:inner}\n\\end{equation}\nThen \\eqref{eq:inner}.",
    "\n\\begin{gather}\nk = l \\label{eq:ga}\n\\end{gather}\nLast \\eqref{eq:ga}.",
    "\n\\begin{equation*}\nq = r\n\\end{equation*}\n\\[ s = t \\]\n$$ u = v $$\n"))
  expect_false("WARNING" %in% build(p)$status)
  txt <- word(p)
  for (x in c("See (2).", "Then (3).", "Last (4).", "(A.1)")) expect_match(txt, x, fixed = TRUE)
  xml <- file.path(tempfile("x"), "word", "document.xml")
  utils::unzip(file.path(p, "submission", "Manuscript_anonymised.docx"), "word/document.xml", exdir = dirname(dirname(xml)))
  xml <- paste(readLines(xml, warn = FALSE, encoding = "UTF-8"), collapse = "")
  expect_false(grepl("\\\\(begin|end|label|tag|qquad)", xml))      # no LaTeX left as text
})

test_that("spaces in folder names and short Windows file names work", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- file.path(tempfile("my folder "), "my paper")
  suppressMessages(capture.output(create_manuscript(p, overleaf_zip = TRUE)))
  expect_false("WARNING" %in% build(p)$status)
  unlink(p, recursive = TRUE)
  expect_false("WARNING" %in% build(paste0(p, ".zip"))$status)
  short <- file.path(tempdir(), "MANUSC~1.DOC")       # what Windows may pass on
  file.copy(file.path(p, "submission", "Manuscript_anonymised.docx"), short, overwrite = TRUE)
  expect_match(docx_text(short), "Table 1: ", fixed = TRUE)
})

test_that("running it again replaces the earlier version and keeps changes", {
  top <- tempfile("again"); dir.create(top)
  p <- file.path(top, "my-paper")
  make <- function(...) suppressMessages(capture.output(create_manuscript(p, overleaf_zip = TRUE, ...)))
  make(); make()
  expect_setequal(list.files(top), c("my-paper", "my-paper.zip"))       # untouched: no backup

  add(p, "01-introduction.tex", "\nMy own text.")
  expect_message(capture.output(create_manuscript(p, overleaf_zip = TRUE)), "kept as")
  old <- list.files(top, "backup", full.names = TRUE)
  expect_length(old, 1)
  expect_true(any(grepl("My own text", readLines(file.path(old, "01-introduction.tex")))))
  expect_false(any(grepl("My own text", readLines(file.path(p, "01-introduction.tex")))))

  writeLines("from Overleaf", paste0(p, ".zip"))                        # a zip we did not make
  make()
  expect_length(list.files(top, "backup.*zip$"), 1)

  other <- file.path(top, "photos"); dir.create(other); file.create(file.path(other, "a.jpg"))
  expect_error(create_manuscript(other), "not a jbrsubmit manuscript")
  expect_true(file.exists(file.path(other, "a.jpg")))
  old <- setwd(p); on.exit(setwd(old))
  expect_error(create_manuscript(p), "working inside")
})

test_that("a newer Overleaf zip replaces the unpacked folder", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper(overleaf_zip = TRUE)
  z <- file.path(tempfile("dl"), "paper.zip"); dir.create(dirname(z)); file.copy(paste0(p, ".zip"), z)
  build(z); build(z)
  expect_setequal(list.files(dirname(z)), c("paper", "paper.zip"))
  add(file.path(dirname(z), "paper"), "04-results.tex", "\nEdited here.")
  build(z)
  expect_length(list.files(dirname(z), "backup"), 1)
})

test_that("a project with another structure is refused with instructions", {
  d <- tempfile("proj"); dir.create(file.path(d, "sections"), recursive = TRUE)
  writeLines(c("\\documentclass{article}", "\\title{T}", "\\begin{document}", "\\input{sections/intro}",
               "\\input{method}", "\\input{gone}", "\\end{document}"), file.path(d, "proposal.tex"))
  writeLines("\\section{I}", file.path(d, "sections", "intro.tex"))
  writeLines("\\section{M}", file.path(d, "method.tex"))
  msg <- tryCatch(build_submission(d), error = conditionMessage)
  for (x in c("rename it to main.tex", "sections/intro.tex", "gone.tex", "method.tex", "references.bib is missing",
              "title-page.tex is missing", "abstract environment", "printbibliography", "check_structure = FALSE"))
    expect_match(msg, x, fixed = TRUE)
  expect_false(dir.exists(file.path(d, "submission")))
  expect_equal(structure_problems(new_paper()), character())
})

test_that("a refused zip leaves the earlier version alone", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper(overleaf_zip = TRUE)
  z <- paste0(p, ".zip")
  unlink(p, recursive = TRUE)
  build(z)
  bad <- tempfile("bad"); dir.create(bad); writeLines("\\documentclass{article}", file.path(bad, "paper.tex"))
  unlink(z); zip::zip(z, files = "paper.tex", root = bad)
  expect_error(build_submission(z), "rename it to main.tex", fixed = TRUE)
  expect_true(file.exists(file.path(p, "submission", "Manuscript_anonymised.docx")))
  expect_length(list.files(dirname(p), paste0(basename(p), "-backup")), 0)
})

test_that("extra and emptied sections are accepted", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper()
  m <- readLines(file.path(p, "main.tex"))
  writeLines(sub("\\input{04-results}", "\\input{04-results}\n\\input{04b-study-2}", m, fixed = TRUE), file.path(p, "main.tex"))
  writeLines("\\section{Study 2}\nMore.", file.path(p, "04b-study-2.tex"))
  writeLines("", file.path(p, "07-ai-declaration.tex"))
  expect_false("WARNING" %in% build(p)$status)
})

test_that("tables and figures move to the end and leave a marker", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper()
  add(p, "03-method.tex", paste0(
    "\n\\begin{table}[t]\\caption{Sample.}\\label{tab:in_text}\\begin{tabular}{lc}\\toprule a & b\\\\\\midrule 1 & 2\\\\",
    "\\bottomrule\\end{tabular}\\end{table}\n\\emph{Note.} Kept with it.\n\nSee Table~\\ref{tab:in_text} and Figure~\\ref{fig:two}.\n",
    "\n\\begin{figure}[t]\\includegraphics{figure-main-effect.png}\\caption{Second.}\\label{fig:two}\\end{figure}\n\nLast words.\n"))
  # without \insertabout the marker follows the first mention
  f <- file.path(p, "04-results.tex"); writeLines(grep("insertabout", readLines(f), invert = TRUE, value = TRUE), f)
  at <- function(x, txt) { i <- regexpr(x, txt, fixed = TRUE)[1]; expect_gt(i, 0, label = x); i }

  expect_false("WARNING" %in% build(p)$status)
  txt <- word(p)
  order <- vapply(c("[Insert Table 1 about here]", "See Table 1 and Figure 1.", "[Insert Figure 1 about here]", "Last words.",
                    "Table 2 reports", "[Insert Table 2 about here]", "[Insert Figure 2 about here]", "\nReferences",
                    "Sample.", "Kept with it.", "Descriptive statistics and correlations.", "Second.", "Main effect of X",
                    "Appendix A. Measurement items"), at, 1L, txt = txt)
  expect_false(is.unsorted(order))
  expect_length(gregexpr("[Insert Table 2", txt, fixed = TRUE)[[1]], 1)

  # every table, every figure and the appendix start a new page
  d <- tempfile("x")
  utils::unzip(file.path(p, "submission", "Manuscript_anonymised.docx"), "word/document.xml", exdir = d)
  xml <- paste(readLines(file.path(d, "word", "document.xml"), warn = FALSE, encoding = "UTF-8"), collapse = "")
  tail <- sub(".*>References<", "", xml)
  expect_length(gregexpr('w:type="page"', tail, fixed = TRUE)[[1]], 5)
  expect_false(grepl("newpage", xml, fixed = TRUE))

  build(p, floats = "in_text")
  txt <- word(p)
  expect_false(grepl("about here", txt))
  expect_lt(at("Sample.", txt), at("Last words.", txt))
})

test_that("a marker does not count as mentioning a table", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper()
  writeLines("\\section{Results}\\label{sec:results}\nFigure~\\ref{fig:main}.\n\n\\insertabout{Table~\\ref{tab:descriptives}}",
             file.path(p, "04-results.tex"))
  r <- build(p)
  expect_true(any(r$status == "WARNING" & grepl("Never mentioned: Table 1", r$found)))
  expect_match(word(p), "[Insert Table 1 about here]", fixed = TRUE)
})

test_that("the BibTeX commands give a References heading", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper()
  f <- file.path(p, "main.tex")
  writeLines(sub("\\printbibliography[title=References]", "\\bibliographystyle{apalike}\n\\bibliography{references}",
                 readLines(f), fixed = TRUE), f)
  build(p)
  expect_match(word(p), "\nReferences\n", fixed = TRUE)
})

test_that("templates can be chosen, and unfinished ones say so", {
  t <- journal_templates()
  expect_equal(t$status[t$template == "JBR"], "ready")
  expect_true(all(c("JACR", "JM", "IJRM") %in% t$template[t$status == "under construction"]))
  expect_equal(get_journal("jbr")$id, "JBR")
  expect_equal(get_journal("Journal of Business Research")$id, "JBR")

  p <- tempfile("paper")
  expect_error(create_manuscript(p, template = "JM"), "Journal of Marketing) is under construction", fixed = TRUE)
  expect_false(file.exists(p))
  expect_error(create_manuscript(p, template = "XYZ"), "no template \"XYZ\"", fixed = TRUE)
  expect_error(build_submission(new_paper(), template = "IJRM"), "under construction")
  expect_error(jbr_word(template = "JACR"), "under construction")
})

test_that("a new journal needs only an entry with its own limits", {
  skip_if_not(rmarkdown::pandoc_available("3.0"))
  p <- new_paper()
  build(p)
  j <- list(id = "NEW", name = "New Journal", abstract_words = 10, keywords = c(1, 2))      # no other rules
  e <- new_checks()
  docx <- file.path(p, "submission", "Manuscript_anonymised.docx")
  check_rules(e, list(title = "T", abstract = strrep("word ", 12), keywords = c("a", "b", "c"), text = docx_text(docx),
                      docx = docx, ids = "Nobody Here", pictures = character()), j)
  w <- e$results[e$results$status == "WARNING", ]
  expect_setequal(w$topic, c("Abstract", "Keywords"))
  expect_setequal(w$rule, c("At most 10 words", "1 to 2"))
  expect_false(any(grepl("Length|Highlights|Competing", e$results$topic)))
})
