;;; pellide-view.el --- Shell out to PELLIDE for a condensed view -*-
;;; lexical-binding: t; -*-

(defgroup pellide-view nil
  "Shell buffer/region out to the PELLIDE tool for a condensed view."
  :group 'tools)

(defcustom pellide-view-command "pellide"
  "Shell command to run. Reads source on stdin, writes condensed view on stdout."
  :type 'string)

(defcustom pellide-view-command-args nil
  "Extra CLI args to pass to `pellide-view-command'."
  :type '(repeat string))

(defvar-local pellide-view--original nil
  "Buffer-local stash of the pre-toggle source, used by `pellide-view-toggle-in-place'.")

(defun pellide-view--run (text)
  "Pipe TEXT through `pellide-view-command'; return its stdout as a string."
  (with-temp-buffer
    (insert text)
    (let ((exit-code (apply #'call-process-region
                             (point-min) (point-max)
                             pellide-view-command t t nil
                             pellide-view-command-args)))
      (unless (zerop exit-code)
        (error "%s exited %s: %s" pellide-view-command exit-code (buffer-string)))
      (buffer-string))))

;;;###autoload
(defun pellide-view-region-or-buffer ()
  "Shell the region (or whole buffer) out to PELLIDE; show the result read-only
in a `*PELLIDE View*' side window. Non-destructive -- source buffer is untouched."
  (interactive)
  (let* ((text (if (use-region-p)
                    (buffer-substring-no-properties (region-beginning) (region-end))
                  (buffer-string)))
         (mode major-mode)
         (result (pellide-view--run text))
         (out-buf (get-buffer-create "*PELLIDE View*")))
    (with-current-buffer out-buf
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert result)
        (funcall mode)
        (setq buffer-read-only t)))
    (display-buffer out-buf
                     '((display-buffer-reuse-window display-buffer-in-side-window)
                       (side . right) (window-width . 0.5)))))

;;;###autoload
(defun pellide-view-toggle-in-place ()
  "Toggle the CURRENT buffer's text between source and PELLIDE's condensed view.
Destructive: only safe if you don't edit while in the condensed view --
PELLIDE is not assumed invertible, so toggling back just restores the stashed
original, discarding any edits made to the condensed text."
  (interactive)
  (if pellide-view--original
      (let ((orig pellide-view--original)
            (modified (buffer-modified-p)))
        (setq pellide-view--original nil)
	(setq buffer-read-only nil)
        (erase-buffer)
        (insert orig)
        (set-buffer-modified-p modified))
    (let ((orig (buffer-string))
          (modified (buffer-modified-p)))
      (erase-buffer)
      (insert (pellide-view--run orig))
      (setq buffer-read-only t)
      (setq pellide-view--original orig)
      (set-buffer-modified-p modified))))

(global-set-key (kbd "C-c p v") #'pellide-view-region-or-buffer)
(global-set-key (kbd "C-c p t") #'pellide-view-toggle-in-place)

(setq pellide-view-command "~/projects/rebol/pellide")

(provide 'pellide-view)
