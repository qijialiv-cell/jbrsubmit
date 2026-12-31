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
