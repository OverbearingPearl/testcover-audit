;;; options-tests.el --- Tests for testcover-audit-options -*- lexical-binding: t; -*-

;;; Commentary:

;; The options are load-bearing: the report layer reads the two colour
;; thresholds and the format, the scan layer reads the two file filters.  These
;; tests pin the invariants the package relies on, not the default numbers.

;;; Code:

(require 'ert)
(require 'testcover-audit-options)
(require 'testcover-audit-report)
(require 'testcover-audit-scan)

(ert-deftest options-tests--defaults ()
  "Test that default options are meaningful."
  (should (>= testcover-audit-green-threshold 0))
  (should (>= testcover-audit-yellow-threshold 0))
  (should (memq testcover-audit-report-format '(table list)))
  (should (integerp testcover-audit-ci-threshold))
  (should (listp testcover-audit-exclude-files)))

(ert-deftest options-tests--thresholds-are-ordered ()
  "Green must sit at or above yellow, and every threshold stay in 0..100.

The report layer picks the first matching branch, so a green threshold
below the yellow one would make the yellow band unreachable."
  (should (> testcover-audit-green-threshold
             testcover-audit-yellow-threshold))
  (dolist (threshold (list testcover-audit-green-threshold
                           testcover-audit-yellow-threshold
                           testcover-audit-ci-threshold
                           testcover-audit-low-coverage-threshold))
    (should (numberp threshold))
    (should (<= 0 threshold 100))))

(ert-deftest options-tests--report-format-is-honoured ()
  "Both values of `testcover-audit-report-format' reach the renderer.

The percent face must also follow the thresholds, since the format test
would still pass while every cell rendered in the same colour."
  (let ((rows '(("foo" 100) ("bar" 60) ("baz" 10)))
        (headers '(("Name" text) ("Cov" percent))))
    (let ((testcover-audit-report-format 'table))
      (with-temp-buffer
        (testcover-audit-report--insert-table headers rows)
        ;; A table writes a header line, a rule, and one line per row.
        (should (= (count-lines (point-min) (point-max)) 5))
        (goto-char (point-min))
        (should (search-forward "Name" nil t))
        (should (search-forward "foo" nil t))))
    (let ((testcover-audit-report-format 'list))
      (with-temp-buffer
        (testcover-audit-report--insert-table headers rows)
        (goto-char (point-min))
        (should (search-forward "Name: foo, Cov: 100%" nil t)))))
  (let ((testcover-audit-green-threshold 80)
        (testcover-audit-yellow-threshold 50))
    (should (eq (testcover-audit-report--face-for-percent 100) 'success))
    (should (eq (testcover-audit-report--face-for-percent 80) 'success))
    (should (eq (testcover-audit-report--face-for-percent 79) 'warning))
    (should (eq (testcover-audit-report--face-for-percent 50) 'warning))
    (should (eq (testcover-audit-report--face-for-percent 49) 'error))))

(ert-deftest options-tests--file-filters-reach-the-scan ()
  "`testcover-audit-exclude-files' and `-test-file-regexp' filter scans.

Both options are only read by `testcover-audit-scan--source-files', so a
test that merely checked their default values would pass while the scan
ignored them."
  (let* ((dir (make-temp-file "testcover-audit-options-" t))
         (keep (expand-file-name "keep.el" dir))
         (test-file (expand-file-name "keep-test.el" dir))
         (hidden (expand-file-name ".hidden.el" dir)))
    (unwind-protect
        (progn
          (dolist (file (list keep test-file hidden))
            (write-region ";; noise\n" nil file))
          (let ((files (testcover-audit-scan--source-files dir)))
            (should (member (file-truename keep) files))
            ;; Test files are dropped by the default test-file regexp.
            (should-not (member (file-truename test-file) files))
            ;; Dot files are dropped by the default exclude list.
            (should-not (member (file-truename hidden) files))
            (should (= 1 (length files))))
          ;; Setting the test-file regexp to nil includes test files.
          (let ((testcover-audit-test-file-regexp nil))
            (should (member (file-truename test-file)
                            (testcover-audit-scan--source-files dir))))
          ;; Clearing the exclude list brings the dot file back.
          (let ((testcover-audit-exclude-files nil))
            (should (member (file-truename hidden)
                            (testcover-audit-scan--source-files dir)))))
      (delete-directory dir t))))

(provide 'options-tests)

;;; options-tests.el ends here
