guide_text <- function() paste(
  "jbrsubmit: write a paper, get the Word files for the Journal of Business Research.",
  "",
  "Way 1: Overleaf or LaTeX",
  "  1. create_manuscript(\"my-paper\", overleaf_zip = TRUE)",
  "  2. In Overleaf: New Project > Upload Project > my-paper.zip, then write.",
  "  3. Download the source zip and run build_submission(\"downloaded.zip\")",
  "",
  "Way 2: R Markdown in RStudio",
  "  1. File > New File > R Markdown > From Template > JBR manuscript (Word)",
  "  2. Write, then press Knit.",
  "",
  "Both ways check your paper against JBR's guide and write JBR_report.html.",
  "Journals: template = \"JBR\" is the default. See journal_templates() for others.",
  "To see this message again: jbr_help()", sep = "\n")

in_red <- function(x) paste(cli::col_red(strsplit(x, "\n")[[1]]), collapse = "\n")

#' Show how to use jbrsubmit
#'
#' Prints the short guide that also appears when the package is loaded. To hide
#' it when loading, use `suppressPackageStartupMessages(library(jbrsubmit))`.
#'
#' @return Nothing. Called to print the guide.
#' @export
#' @examples
#' jbr_help()
jbr_help <- function() message(in_red(guide_text()))

.onAttach <- function(libname, pkgname) packageStartupMessage(in_red(guide_text()))
