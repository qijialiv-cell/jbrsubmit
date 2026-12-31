# Replacing an earlier version without losing anyone's writing ------------------
# A hidden file records what the package put in a folder. When the folder is
# replaced and something in it has changed since, it is renamed, not deleted.

record_file <- ".jbrsubmit"

folder_sums <- function(dir) {
  f <- list.files(dir, recursive = TRUE, all.files = TRUE)
  f <- f[!grepl("(^|/)(\\.DS_Store|\\.Rhistory|\\.jbrsubmit)$|(^|/)\\.Rproj\\.user/", f)]
  sums <- tools::md5sum(file.path(dir, f))
  names(sums) <- f
  sums
}

write_record <- function(dir, zip = NULL) {
  s <- folder_sums(dir)
  if (!is.null(zip)) s <- c(s, "<zip>" = unname(tools::md5sum(zip)))
  save(paste(s, names(s)), file.path(dir, record_file))
}

read_record <- function(dir) {
  f <- file.path(dir, record_file)
  if (!file.exists(f)) return(NULL)
  x <- read(f)
  stats::setNames(sub(" .*", "", x), sub("^[^ ]* ", "", x))
}

# TRUE if the folder holds anything the package did not put there
is_changed <- function(dir, ignore = "^$") {
  old <- read_record(dir)
  if (is.null(old)) return(TRUE)
  now <- folder_sums(dir)
  now <- now[!grepl(ignore, names(now))]
  !all(names(now) %in% names(old)) || !identical(unname(now), unname(old[names(now)]))
}

# Moves a file or folder to a backup name, or deletes it when nothing would be lost
make_way <- function(path, keep) {
  if (!keep) {
    unlink(path, recursive = TRUE)
    if (file.exists(path)) stop("Could not replace '", path, "'. Close any open files in it and try again.", call. = FALSE)
    return(invisible())
  }
  ext <- if (dir.exists(path)) "" else ".zip"
  base <- paste0(sub("\\.zip$", "", path, ignore.case = TRUE), "-backup-", format(Sys.time(), "%Y%m%d-%H%M%S"))
  to <- paste0(base, ext); i <- 1
  while (file.exists(to)) { i <- i + 1; to <- paste0(base, "-", i, ext) }
  if (!suppressWarnings(file.rename(path, to)))
    stop("Could not replace '", path, "'. Close any open files in it and try again.", call. = FALSE)
  message("Your earlier version had changes, so it was kept as: ", to)
}

# Clears `dir` for a new version, or stops when that would be wrong
replace_folder <- function(dir, overwrite, is_paper, ignore = "^$") {
  if (!file.exists(dir) || !length(list.files(dir, all.files = TRUE, no.. = TRUE))) return(invisible())
  if (!overwrite)
    stop("'", dir, "' already exists. Use overwrite = TRUE, or choose another name.", call. = FALSE)
  if (!dir.exists(dir) || !(file.exists(file.path(dir, record_file)) || is_paper(dir)))
    stop("'", dir, "' already exists and is not a jbrsubmit manuscript, so it was not replaced. Choose another name.", call. = FALSE)
  here <- paste0(normalizePath(getwd(), winslash = "/"), "/")
  if (startsWith(here, paste0(normalizePath(dir, winslash = "/"), "/")))
    stop("R is working inside '", dir, "'. Move out of it first, for example with setwd(\"..\").", call. = FALSE)
  make_way(dir, keep = is_changed(dir, ignore))
}
