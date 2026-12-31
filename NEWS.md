# jbrsubmit 0.4.0

* All tables and figures now go to the end of the Word file, one per page, wherever they are in LaTeX. The text keeps "[Insert Table 1 about here]". Use `floats = "in_text"` to leave them in place.
* New in the template: `\insertabout{}` sets where that line goes, and `[H]` stops tables and figures from floating in Overleaf.
* New argument `template = "JBR"`. JACR, JM and IJRM are listed as under construction: see `journal_templates()`.
* Papers that use `\bibliography{}` get their "References" heading.

# jbrsubmit 0.3.0

* `build_submission()` stops at the start when a project does not have the template's structure, and lists what to correct in Overleaf. Use `check_structure = FALSE` to convert it anyway.

# jbrsubmit 0.2.0

* Running `create_manuscript()` or `build_submission()` on the same name again replaces the earlier version. If you had changed it, it is kept as a backup.

# jbrsubmit 0.1.2

* Fixed an error on Windows when a file or folder name contains a space.

# jbrsubmit 0.1.1

* Fixed `build_submission()` stopping with "'to' must be a finite number" on recent versions of Pandoc.
* The check for unmentioned tables and figures works on all supported versions of Pandoc.

# jbrsubmit 0.1.0

* First version, with two ways to write a paper:
  * LaTeX or Overleaf: `create_manuscript()` and `build_submission()`.
  * R Markdown: the "JBR manuscript" template and the `jbr_word()` format.
* Problems are R warnings, listed in `JBR_report.html`. `jbr_help()` shows a short guide.
