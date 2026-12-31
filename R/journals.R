# The journals. Everything that differs between them is in this file, so a new
# journal needs one entry here, plus its own files if its layout differs.
#
# To add a journal, replace its under_construction() entry with a list like JBR's:
#   name, guide, guide_read   full name, web address of the author guide, when it was read
#   template                  folder in inst/ with the LaTeX files for create_manuscript()
#   reference_docx, csl       Word styles and citation style, in inst/word-format/
#   floats                    "end" or "in_text": where tables and figures go
#   abstract_words, pages, words, highlights, highlight_chars, bio_words,
#   keywords, figure_px       the limits; leave one out and it is not checked
#   keywords_rule             optional wording, when the numbers alone do not explain the rule
#   avoid_and_of              TRUE when keywords should not contain "and" or "of"
#   line_chars, page_lines    characters per line and lines per page, for the page estimate
#   declarations              web address of the competing interests form, if there is one

under_construction <- function(name) list(name = name, ready = FALSE)

journals <- list(
  JBR = list(
    name = "Journal of Business Research", ready = TRUE,
    guide = "https://www.sciencedirect.com/journal/journal-of-business-research/publish/guide-for-authors",
    guide_read = "December 2026",
    template = "template", reference_docx = "jbr-reference.docx", csl = "apa.csl", floats = "end",
    abstract_words = 150, pages = 45, words = 8000,
    keywords = c(4, 6), keywords_rule = "4 to 6 (the guide also says 1 to 7; 4 to 6 meets both)", avoid_and_of = TRUE,
    highlights = c(3, 5), highlight_chars = 85, bio_words = 100, figure_px = 1063,
    line_chars = 88, page_lines = 23,
    declarations = "https://declarations.elsevier.com/"
  ),
  JACR = under_construction("Journal of the Association for Consumer Research"),
  JM   = under_construction("Journal of Marketing"),
  IJRM = under_construction("International Journal of Research in Marketing")
)

#' List the journal templates
#'
#' Shows which journals the `template` argument accepts, and which are ready.
#'
#' @return A data frame with the columns `template`, `journal` and `status`.
#' @export
#' @examples
#' journal_templates()
journal_templates <- function() {
  data.frame(template = names(journals),
             journal = vapply(journals, `[[`, "", "name"),
             status = ifelse(vapply(journals, `[[`, TRUE, "ready"), "ready", "under construction"),
             row.names = NULL)
}

# Finds a journal by its short or full name, or stops with an explanation
get_journal <- function(template) {
  if (!is.character(template) || length(template) != 1 || is.na(template))
    stop("`template` must be one name, for example \"JBR\".", call. = FALSE)
  names_all <- vapply(journals, `[[`, "", "name")
  id <- names(journals)[toupper(names(journals)) == toupper(trimws(template)) | tolower(names_all) == tolower(trimws(template))]
  ready <- paste(names(journals)[vapply(journals, `[[`, TRUE, "ready")], collapse = ", ")
  if (!length(id))
    stop("There is no template \"", template, "\". Ready to use: ", ready, ". See journal_templates().", call. = FALSE)
  j <- journals[[id]]
  if (!j$ready)
    stop("The template \"", id, "\" (", j$name, ") is under construction. Ready to use: ", ready, ".", call. = FALSE)
  j$id <- id
  j
}

# "3 to 5", or "3" when both ends are the same
span <- function(x) if (x[1] == x[2]) format(x[1]) else paste(x[1], "to", x[2])
