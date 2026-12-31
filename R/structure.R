# Checks that a project has the template's structure before anything is converted

needed_files <- c("00-abstract.tex" = "the abstract", "01-introduction.tex" = "the introduction",
                  "references.bib" = "the references", "title-page.tex" = "the title page with the authors")

# Returns the problems found in a project folder, each as "what is wrong: what to do"
structure_problems <- function(dir, main = "main.tex") {
  tex <- list.files(dir, "\\.tex$", recursive = TRUE, ignore.case = TRUE)
  if (!length(tex)) return("There are no .tex files: in Overleaf, download the source, not the PDF.")
  out <- character()
  folder <- c(dir, list.dirs(dir, recursive = FALSE))
  folder <- folder[file.exists(file.path(folder, main))]
  if (!length(folder)) {
    is_main <- vapply(tex, function(f) grepl("\\\\documentclass", no_comments(read(file.path(dir, f)))) &&
                        !basename(f) %in% c("title-page.tex", "highlights.tex", "biographies.tex"), TRUE)
    guess <- tex[is_main]
    out <- if (length(guess)) sprintf("%s is missing: your main file seems to be '%s', so rename it to %s and keep it in the top folder.",
                                      main, guess[1], main)
           else sprintf("%s is missing: add it from the template.", main)
    folder <- dir
    text <- if (length(guess)) no_comments(read(file.path(dir, guess[1]))) else ""
    if (length(guess)) folder <- dirname(file.path(dir, guess[1]))
  } else {
    folder <- folder[1]
    text <- no_comments(read(file.path(folder, main)))
  }

  asked <- sub(".*\\{\\s*(.*?)\\s*\\}", "\\1", find("\\\\(input|include)\\s*\\{[^}]+\\}", text), perl = TRUE)
  asked <- ifelse(grepl("\\.tex$", asked), asked, paste0(asked, ".tex"))
  deep <- asked[grepl("/", asked)]
  if (length(deep))
    out <- c(out, sprintf("Files are in subfolders (%s): move them next to %s and correct the \\input lines.",
                          paste(deep, collapse = ", "), main))
  flat <- setdiff(asked, deep)
  gone <- flat[!file.exists(file.path(folder, flat))]
  if (length(gone))
    out <- c(out, sprintf("%s asks for files that do not exist (%s): add them, or delete those \\input lines.",
                          main, paste(gone, collapse = ", ")))
  odd <- setdiff(flat, gone)
  odd <- odd[!grepl("^[0-9]{2}[a-z]?-", odd)]
  if (length(odd))
    out <- c(out, sprintf("Section files have no number (%s): name them like 03-method.tex.", paste(odd, collapse = ", ")))

  missing <- names(needed_files)[!file.exists(file.path(folder, names(needed_files)))]
  missing <- setdiff(missing, gone)
  if (length(missing))
    out <- c(out, sprintf("%s is missing: add a file with this name for %s.", missing, needed_files[missing]))
  unused <- setdiff(c("00-abstract.tex", "01-introduction.tex"), c(asked, missing, gone))
  if (length(unused) && nzchar(text))
    out <- c(out, sprintf("%s is not used: add \\input{%s} to %s.", unused, sub("\\.tex$", "", unused), main))

  if (nzchar(text)) {
    if (grepl("\\\\begin\\{frontmatter\\}", text))
      out <- c(out, "The Elsevier 'frontmatter' layout is not supported: use main.tex from the template.")
    else {
      if (!grepl("\\\\title\\s*(\\[[^]]*\\])?\\{", text)) out <- c(out, sprintf("There is no \\title{...} in %s: add it.", main))
      if (!grepl("\\\\begin\\{abstract\\}", text))
        out <- c(out, sprintf("There is no abstract environment in %s: put \\input{00-abstract} between \\begin{abstract} and \\end{abstract}.", main))
    }
    if (!grepl("\\\\(printbibliography|bibliography\\{)", text))
      out <- c(out, sprintf("There is no reference list in %s: add \\printbibliography.", main))
  }
  out
}

check_project <- function(dir, main) {
  p <- structure_problems(dir, main)
  if (!length(p)) return(invisible())
  old <- options(warning.length = 8000L)            # or R cuts the message at 1000 characters
  on.exit(options(old))
  stop("This project does not have the jbrsubmit structure, so no Word files were made.\n\n",
       "Please correct this in Overleaf, then download the source zip again:\n",
       paste0("  ", seq_along(p), ". ", p, collapse = "\n"),
       "\n\nThe expected structure, with all files in one folder:\n",
       "  main.tex               title and keywords; joins the sections with \\input\n",
       "  00-abstract.tex\n",
       "  01-introduction.tex    then one numbered file per section: 02-..., 03-...\n",
       "  references.bib\n",
       "  title-page.tex         authors, affiliations, funding\n",
       "  highlights.tex, biographies.tex   (optional)\n\n",
       "Easiest way: run create_manuscript(\"my-paper\", overleaf_zip = TRUE), upload that zip to\n",
       "Overleaf, and paste your text into its files.\n",
       "To convert the project as it is, add check_structure = FALSE. Parts may be missing.",
       call. = FALSE)
}
