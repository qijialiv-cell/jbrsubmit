#' R Markdown format for JBR manuscripts
#'
#' A Word output format with the Journal of Business Research layout, APA 7
#' citations, and numbered tables, figures and equations. Use it through the
#' template: in RStudio, File > New File > R Markdown > From Template > JBR
#' manuscript, then press Knit.
#'
#' @param number_sections Number the section headings?
#' @param check After knitting, check the result against JBR's rules, give a
#'   warning for each problem, write `JBR_report.html`, and save numbered
#'   copies of the figures in the `figures` folder?
#' @param reference_docx,csl Optional paths to your own Word style file and
#'   citation style. The defaults are JBR's layout and APA 7.
#' @param open_report Open `JBR_report.html` after knitting? By default it opens
#'   when there are warnings. See [build_submission()].
#' @param template The journal. Only `"JBR"` is ready: see [journal_templates()].
#' @param ... Passed on to [bookdown::word_document2()].
#'
#' @return An R Markdown output format.
#' @export
#' @examples
#' jbr_word()
jbr_word <- function(number_sections = TRUE, check = TRUE,
                     reference_docx = NULL, csl = NULL, open_report = NULL,
                     template = "JBR", ...) {
  j <- get_journal(template)
  if (is.null(reference_docx)) reference_docx <- word_file(j$reference_docx)
  if (is.null(csl)) csl <- word_file(j$csl)
  format <- bookdown::word_document2(
    reference_docx = reference_docx, number_sections = number_sections, global_numbering = TRUE,
    pandoc_args = c("--csl", rmarkdown::pandoc_path_arg(csl), "--citeproc",
                    "--lua-filter", rmarkdown::pandoc_path_arg(word_file("jbr.lua"))), ...)
  # Citations already run in pandoc_args, before the APA filter: not a second time
  format$pandoc$convert_fun <- function(input, to, from, output, citeproc, options, verbose, ...)
    rmarkdown::pandoc_convert(input, to, from, output, citeproc = FALSE, options, verbose, ...)
  if (check) {
    home <- NULL                       # the folder of the user's file; knitting may use a copy
    first <- format$pre_knit
    format$pre_knit <- function(input, ...) {
      home <<- dirname(normalizePath(input))
      if (is.function(first)) first(input, ...)
    }
    before <- format$post_processor
    format$post_processor <- function(metadata, input_file, output_file, clean, verbose) {
      if (is.function(before)) output_file <- before(metadata, input_file, output_file, clean, verbose)
      check_knitted(metadata, input_file, output_file, home, j, open_report)
      output_file
    }
  }
  format
}

# Checks that can be made on a knitted manuscript
check_knitted <- function(meta, md_file, docx, home, j, open_report = NULL) {
  e   <- new_checks()
  all <- docx_text(docx)
  src <- paste(read(md_file), collapse = "\n")
  lost <- unique(find("[\\w:.-]+(?=\\?[,;)])", all))
  lost <- lost[vapply(lost, function(x) grepl(paste0("@", x), src, fixed = TRUE), TRUE)]
  e$add("References", !length(lost), if (length(lost)) paste("Not in the .bib file:", paste(lost, collapse = ", "))
        else "Every cited work is in the .bib file", "Every cited work must be in the reference list", "Add them to the .bib file")
  if (!is.null(meta$author)) e$add("Anonymity", FALSE, "The document header has an author line",
                                   "The manuscript must not identify the authors", "Delete the author line")
  side <- function(f) {                # another file in the folder, without comments
    f <- file.path(home, f)
    if (file.exists(f)) gsub("(?s)<!--.*?-->", "", paste(read(f), collapse = "\n"), perl = TRUE)
  }
  hl <- side("highlights.Rmd")
  if (!is.null(hl)) {
    hl <- strsplit(hl, "\n")[[1]]
    hl <- trimws(sub("^[-*] +", "", grep("^[-*] +", hl, value = TRUE)))
  }
  t <- if (file.exists(tp <- file.path(home, "title-page.Rmd"))) rmarkdown::yaml_front_matter(tp)
  # Numbered copies of the figures, for upload as separate files
  figs <- gsub("<span id=\"[^\"]*\"></span>", "", read(md_file))
  figs <- grep("^!\\[Figure [0-9]+: .*\\]\\([^) ]+", figs, value = TRUE)
  for (f in figs) {
    path <- sub(".*\\]\\(([^) ]+).*$", "\\1", f)
    if (!file.exists(path)) path <- file.path(dirname(md_file), path)
    all_types <- paste0(sub("\\.[^.]+$", "", path), c(".png", ".pdf", ".jpg", ".tiff"))
    dir.create(file.path(home, "figures"), showWarnings = FALSE)
    for (g in all_types[file.exists(all_types)])
      file.copy(g, file.path(home, "figures", paste0("Figure_", sub("^!\\[Figure ([0-9]+):.*", "\\1", f),
                                                    ".", tools::file_ext(g))), overwrite = TRUE)
  }
  check_rules(e, j = j, p = list(
    title = meta$title, title_page_title = t$title, abstract = meta$abstract, keywords = as.character(meta$keywords),
    docx = docx, text = all, highlights = hl,
    ids = if (length(t$authors)) clean_ids(unlist(lapply(t$authors, `[[`, "name")),
                                           unlist(lapply(t$affiliations, `[[`, "address")), t$corresponding$email),
    bios = if (!is.null(b <- side("biographies.Rmd"))) count_bios(b),
    pictures = list.files(file.path(home, "figures"), "^Figure_", full.names = TRUE)))
  finish_checks(e, home, basename(docx), j, open_report)
}
