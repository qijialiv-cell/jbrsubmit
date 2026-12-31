#' Create a new JBR manuscript folder
#'
#' Copies the LaTeX template: one file per section, a title page, highlights,
#' biographies and a reference list. The same folder works in Overleaf and R.
#'
#' @param path Folder to create.
#' @param overleaf_zip If `TRUE`, also writes a zip file beside the folder,
#'   ready for Overleaf's New Project > Upload Project.
#' @param overwrite Replace an earlier manuscript of the same name, and its zip?
#'   If you changed anything in it, the earlier version is kept beside the new
#'   one with "-backup-" and the time in its name. Folders that are not
#'   manuscripts are never replaced. To be asked for another name instead, use
#'   `FALSE`, or set `options(jbrsubmit.overwrite = FALSE)` for good.
#' @param template The journal, by its short name. Only `"JBR"` is ready. The
#'   others are under construction: see [journal_templates()].
#' @param ... Not used. Needed by RStudio's New Project window.
#'
#' @return Invisibly, the path of the new folder.
#' @export
#' @examples
#' create_manuscript(file.path(tempdir(), "example-paper"))
create_manuscript <- function(path, overleaf_zip = FALSE,
                              overwrite = getOption("jbrsubmit.overwrite", TRUE),
                              template = "JBR", ...) {
  j <- get_journal(template)
  path <- sub("[/\\\\]+$", "", path)
  z <- paste0(path, ".zip")
  if (overleaf_zip && file.exists(z) && !overwrite)
    stop("'", z, "' already exists. Use overwrite = TRUE, or choose another name.", call. = FALSE)
  made <- if (dir.exists(path)) read_record(path)["<zip>"]        # the zip made with that folder
  replace_folder(path, overwrite, function(d) all(file.exists(file.path(d, c("main.tex", "01-introduction.tex")))))
  if (overleaf_zip && file.exists(z)) make_way(z, keep = !identical(unname(made), unname(tools::md5sum(z))))
  dir.create(path, recursive = TRUE, showWarnings = FALSE)
  path <- normalizePath(path)
  from <- system.file(j$template, package = "jbrsubmit", mustWork = TRUE)
  file.copy(list.files(from, full.names = TRUE), path)
  writeLines(c("# Click Source to make the Word files in the 'submission' folder.",
               sprintf("jbrsubmit::build_submission(template = \"%s\")", j$id)), file.path(path, "build.R"))
  writeLines(c("Version: 1.0", "", "RestoreWorkspace: No", "SaveWorkspace: No", "Encoding: UTF-8"),
             file.path(path, paste0(basename(path), ".Rproj")))
  cat("Manuscript folder:", path, "\n")
  if (overleaf_zip) {
    z <- paste0(path, ".zip")
    zip::zip(z, files = list.files(path), root = path)
    cat("For Overleaf:     ", z, "\n")
  }
  write_record(path, if (overleaf_zip) z)
  message(in_red(if (overleaf_zip) paste0(
    "Next: upload ", basename(path), ".zip to Overleaf (New Project > Upload Project) and write in the numbered files.\n",
    "Then download the source zip and run build_submission(\"downloaded.zip\").")
    else "Next: write in the numbered .tex files, then run build_submission() on this folder."))
  invisible(path)
}
