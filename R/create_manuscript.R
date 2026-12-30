#' Create a new JBR manuscript folder
#'
#' Copies the LaTeX template: one file per section, a title page, highlights,
#' biographies and a reference list. The same folder works in Overleaf and R.
#'
#' @param path Folder to create. It must be new or empty.
#' @param overleaf_zip If `TRUE`, also writes a zip file beside the folder,
#'   ready for Overleaf's New Project > Upload Project.
#' @param ... Not used. Needed by RStudio's New Project window.
#'
#' @return Invisibly, the path of the new folder.
#' @export
#' @examples
#' create_manuscript(file.path(tempdir(), "example-paper"))
create_manuscript <- function(path, overleaf_zip = FALSE, ...) {
  if (file.exists(path) && length(list.files(path, all.files = TRUE, no.. = TRUE)))
    stop("'", path, "' already exists and is not empty. Choose a new folder.", call. = FALSE)
  dir.create(path, recursive = TRUE, showWarnings = FALSE)
  path <- normalizePath(path)
  from <- system.file("template", package = "jbrsubmit", mustWork = TRUE)
  file.copy(list.files(from, full.names = TRUE), path)
  writeLines(c("# Click Source to make the Word files in the 'submission' folder.",
               "jbrsubmit::build_submission()"), file.path(path, "build.R"))
  writeLines(c("Version: 1.0", "", "RestoreWorkspace: No", "SaveWorkspace: No", "Encoding: UTF-8"),
             file.path(path, paste0(basename(path), ".Rproj")))
  cat("Manuscript folder:", path, "\n")
  if (overleaf_zip) {
    z <- paste0(path, ".zip")
    if (file.exists(z)) stop("'", z, "' already exists.", call. = FALSE)
    zip::zip(z, files = list.files(path), root = path)
    cat("For Overleaf:     ", z, "\n")
  }
  message(in_red(if (overleaf_zip) paste0(
    "Next: upload ", basename(path), ".zip to Overleaf (New Project > Upload Project) and write in the numbered files.\n",
    "Then download the source zip and run build_submission(\"downloaded.zip\").")
    else "Next: write in the numbered .tex files, then run build_submission() on this folder."))
  invisible(path)
}
