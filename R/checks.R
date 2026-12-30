# The JBR checks, shared by build_submission() and jbr_word(). Each result has a
# status: OK, WARNING (a rule is not met) or NOTE (only the author can judge).
# Nothing here stops the Word files from being made.

guide_url <- "https://www.sciencedirect.com/journal/journal-of-business-research/publish/guide-for-authors"

new_checks <- function() {
  e <- new.env(parent = emptyenv())
  e$results <- data.frame(status = character(), topic = character(), found = character(),
                          rule = character(), fix = character())
  e$add <- function(topic, ok, found, rule = "", fix = "", note = FALSE) {
    s <- if (isTRUE(ok)) "OK" else if (note) "NOTE" else "WARNING"
    e$results[nrow(e$results) + 1, ] <- list(s, topic, found, rule, if (s == "OK") "" else fix)
  }
  e
}

# p: title, title_page_title, abstract, keywords, text (of the Word file), docx,
#    ids (names etc.; NULL without a title page), highlights, bios, pictures
check_rules <- function(e, p) {
  add <- e$add
  add("Title", length(p$title) && nzchar(p$title), if (length(p$title) && nzchar(p$title)) p$title else "The title is missing",
      "A concise, informative title", "Add a title")

  k <- count_words(p$abstract)
  add("Abstract", k > 0 && k <= 150, if (k) sprintf("%d words", k) else "The abstract is missing",
      "At most 150 words", if (k) sprintf("Cut at least %d words", k - 150) else "Write an abstract of up to 150 words")
  if (any(grepl("@[[:alnum:]]", p$abstract)))
    add("Abstract", FALSE, "It contains a citation", "Avoid references in the abstract", "Remove the citation, or give it in full", note = TRUE)

  kw <- trimws(p$keywords); kw <- kw[nzchar(kw)]; k <- length(kw)
  add("Keywords", k >= 4 && k <= 6, if (k) sprintf("%d keywords", k) else "The keywords are missing",
      "4 to 6 (the guide also says 1 to 7; 4 to 6 meets both)",
      if (k < 4) sprintf("Add at least %d", 4 - k) else sprintf("Remove at least %d", k - 6))
  bad <- kw[grepl("(^| )(and|of) ", kw)]
  if (length(bad)) add("Keywords", FALSE, paste("Joined with 'and' or 'of':", paste(bad, collapse = "; ")),
                       "Avoid keywords that use 'and' or 'of'", "Use a shorter term, or split it in two")

  k <- estimate_pages(p$text, p$title)
  add("Length: pages", k <= 45, sprintf("About %d pages (an estimate)", k),
      "At most 45 double-spaced pages, not counting the title and abstract pages",
      sprintf("Shorten the paper by about %d pages. Check the exact number in Word", k - 45))
  k <- count_words(p$text)
  add("Length: words", k <= 8000, sprintf("About %s words", format(k, big.mark = ",")),
      "Accepted papers are typically under 8,000 words, everything included",
      sprintf("Plan to cut about %s words", format(k - 8000, big.mark = ",")))

  if (is.null(p$highlights)) {
    add("Highlights", FALSE, "There is no highlights file", "Highlights are encouraged, as a separate file", "Add 3 to 5 highlights", note = TRUE)
  } else {
    k <- length(p$highlights)
    add("Highlights", k >= 3 && k <= 5, sprintf("%d highlights", k), "3 to 5 bullet points",
        if (k < 3) "Add more" else "Remove some")
    for (h in p$highlights[nchar(p$highlights) > 85])
      add("Highlights", FALSE, sprintf("%d characters: \"%s\"", nchar(h), h),
          "At most 85 characters each, including spaces", sprintf("Cut at least %d characters", nchar(h) - 85))
  }

  if (is.null(p$ids)) {
    add("Anonymity", FALSE, "No author names were found in a title page file, so the manuscript cannot be checked for them",
        "The title page is a separate file; reviewers must not see names", "Fill in the title page file")
  } else {
    leak <- p$ids[vapply(p$ids, grepl, TRUE, x = p$text, fixed = TRUE)]
    add("Anonymity", !length(leak), if (length(leak)) paste("Found in the manuscript:", paste(leak, collapse = "; "))
        else "No author name, affiliation or email in the manuscript",
        "The manuscript must not identify the authors", "Remove or reword these")
  }
  d <- tempfile(); utils::unzip(p$docx, "docProps/core.xml", exdir = d)
  core <- paste(read(file.path(d, "docProps/core.xml")), collapse = "")
  ok <- !grepl("<(dc:creator|cp:lastModifiedBy)>[^<]+<", core)
  add("Anonymity", ok, if (ok) "No author name in the Word file's properties" else "The Word file's properties contain an author name",
      "The manuscript must not identify the authors", "Remove the author from the document header")
  if (!is.null(p$title_page_title))
    add("Title page", identical(p$title, p$title_page_title), if (identical(p$title, p$title_page_title))
        "Same title as the manuscript" else "Its title differs from the manuscript's", "", "Use the same title in both files")

  caps <- unique(find("(?m)^(Table|Figure) ([A-Z]\\.)?[0-9]+(?=: )", p$text))
  flat <- gsub("\u00a0", " ", p$text)
  used <- vapply(caps, function(x) {
    n <- gsub(".", "\\.", sub("^\\w+ ", "", x), fixed = TRUE)
    # "Table 2" or later in a list, as in "Tables 1 and 2"
    grepl(paste0(sub(" .*", "", x), "s? (?:[A-Z0-9.]+(?:, | and |, and ))*", n, "(?![0-9]|: |\\.[0-9])"), flat, perl = TRUE)
  }, TRUE)
  gone <- caps[!used]
  add("Tables and figures", !length(gone), if (length(gone)) paste("Never mentioned:", paste(gone, collapse = ", "))
      else "All are mentioned in the text", "Mention every table and figure in the text", "Refer to them, or remove them")
  ok <- !grepl("??", p$text, fixed = TRUE) && !grepl("(#", p$text, fixed = TRUE) && !grepl("CHECK REF", p$text, fixed = TRUE)
  add("Cross-references", ok, if (ok) "All have a number" else "At least one has no number", "",
      "Search the Word file for ??, (# or CHECK REF, and correct the label")

  for (f in p$pictures[grepl("\\.png$", p$pictures, ignore.case = TRUE)]) {
    w <- png_width(f)
    if (!is.na(w) && w < 1063) add("Figures", FALSE, sprintf("%s is %d pixels wide", basename(f), w),
        "At least 300 dpi, which is 1063 pixels for one column", "Export it again at a higher resolution")
  }

  for (b in names(p$bios)[p$bios > 100])
    add("Biographies", FALSE, sprintf("%s: %d words", b, p$bios[[b]]), "At most 100 words per author",
        sprintf("Cut at least %d words", p$bios[[b]] - 100))

  if (grepl("[NAME OF TOOL/SERVICE]", p$text, fixed = TRUE))
    add("AI declaration", FALSE, "It still has the placeholder text", "Declare AI tools used to prepare the manuscript, beyond basic grammar or reference checks",
        "Fill it in, or delete the section if you have nothing to declare", note = TRUE)
  add("Competing interests", FALSE, "This cannot be checked here", "Upload the Word file from Elsevier's declarations tool",
      "Complete https://declarations.elsevier.com/", note = TRUE)
}

# Rough page count for double-spaced 12 pt text with 1 inch margins
estimate_pages <- function(text, title) {
  x <- strsplit(text, "\n")[[1]]
  start <- which(x == title)
  if (length(start)) x <- x[-seq_len(max(start) - 1)]
  own_page <- sum(grepl("^(Table|Figure) ([A-Z]\\.)?[0-9]+: ", x))       # one page each
  x <- x[nzchar(trimws(x)) & !grepl("^  .*(---|   )", x) & !grepl("^  : |^\\[?(Table|Figure) [A-Z0-9.]+: ", x)]
  ceiling(sum(ceiling(nchar(x) / 88)) / 23) + own_page
}

png_width <- function(f) {
  b <- readBin(f, "raw", 24)
  if (length(b) < 24 || !identical(b[2:4], charToRaw("PNG"))) return(NA_integer_)
  sum(as.integer(b[17:20]) * 256^(3:0))
}

# Prints a summary, gives one R warning per problem, and writes the report
finish_checks <- function(e, home, made, open_report = NULL) {
  r <- e$results
  w <- r[r$status == "WARNING", ]; n <- r[r$status == "NOTE", ]
  report <- file.path(home, "JBR_report.html")
  write_report(r, report)
  say <- function(...) message(...)
  say("\nWord files: ", made)
  say("JBR check:  ", sum(r$status == "OK"), " OK, ",
      if (nrow(w)) cli::col_red(nrow(w), " warning(s)") else cli::col_green("no warnings"), ", ", nrow(n), " to check yourself")
  say("Report:     ", report)
  if (nrow(w)) say("\nThe files were made. You can ignore a warning if it does not apply to you.\n")
  one <- function(x) paste0(x$topic, ": ", x$found, ".", if (nzchar(x$rule)) paste0(" JBR: ", x$rule, "."),
                            if (nzchar(x$fix)) paste0(" -> ", x$fix, "."))
  for (i in seq_len(nrow(w))) warning(one(w[i, ]), call. = FALSE, immediate. = TRUE)
  if (is.null(open_report)) open_report <- getOption("jbrsubmit.open_report",
    nrow(w) > 0 && (interactive() || identical(Sys.getenv("RSTUDIO"), "1")))
  if (isTRUE(open_report)) utils::browseURL(report)
  invisible(r)
}

write_report <- function(r, file) {
  esc <- function(x) gsub(">", "&gt;", gsub("<", "&lt;", gsub("&", "&amp;", x, fixed = TRUE), fixed = TRUE), fixed = TRUE)
  rows <- function(d, cols) paste0("<tr>", apply(d[cols], 1, function(x) paste0("<td>", esc(x), "</td>", collapse = "")), "</tr>", collapse = "\n")
  block <- function(status, class, title, intro) {
    d <- r[r$status == status, ]
    if (!nrow(d)) return("")
    cols <- if (status == "OK") c("topic", "found") else c("topic", "found", "rule", "fix")
    head <- c(topic = "Topic", found = "What was found", rule = "What JBR asks", fix = "What to do")[cols]
    paste0("<h2 class='", class, "'>", title, " (", nrow(d), ")</h2><p>", intro, "</p><div class='scroll'><table class='", class, "'><tr>",
           paste0("<th>", head, "</th>", collapse = ""), "</tr>\n", rows(d, cols), "</table></div>")
  }
  k <- sum(r$status == "WARNING")
  html <- c("<!DOCTYPE html><html lang='en'><head><meta charset='utf-8'>",
    "<meta name='viewport' content='width=device-width, initial-scale=1'><title>JBR submission report</title><style>",
    "body{font:16px/1.5 system-ui,sans-serif;max-width:960px;margin:2rem auto;padding:0 1rem;color:#222;background:#fff}",
    "h1{margin-bottom:0}h2{margin:2rem 0 .25rem}.scroll{overflow-x:auto}table{border-collapse:collapse;width:100%}",
    "th,td{text-align:left;vertical-align:top;padding:.5rem .75rem;border-bottom:1px solid #ddd}",
    "h2.w{color:#b00020}table.w{border-top:3px solid #b00020}h2.n{color:#8a5a00}table.n{border-top:3px solid #8a5a00}",
    "h2.o{color:#1b6e3c}table.o{border-top:3px solid #1b6e3c}</style></head><body>",
    "<h1>JBR submission report</h1>",
    paste0("<p>Made on ", format(Sys.time(), "%Y-%m-%d %H:%M"), ". <strong>",
           if (k) sprintf("%d warning%s.", k, if (k == 1) "" else "s") else "No warnings.",
           "</strong> Your Word files were made either way.</p>"),
    block("WARNING", "w", "Warnings", "These do not meet the journal's guide. You can ignore any that do not apply to you."),
    block("NOTE", "n", "Check yourself", "Only you can judge these."),
    block("OK", "o", "Fine", "No action needed."),
    paste0("<p>Based on the <a href='", guide_url, "'>JBR guide for authors</a> as of December 2026. Check the current guide before you submit. ",
           "This report is for you: do not upload it, because it can contain author names.</p></body></html>"))
  save(html, file)
}
