;;; pelide-view.el --- Shell out to PELIDE for a condensed view -*-
;;; lexical-binding: t; -*-

(defgroup pelide-view nil
  "Shell buffer/region out to the PELIDE tool for a condensed view."
  :group 'tools)

(defcustom pelide-view-command "pelide"
  "Shell command to run. Reads source on stdin, writes condensed view on stdout."
  :type 'string)

(defcustom pelide-view-command-args nil
  "Extra CLI args to pass to `pelide-view-command'."
  :type '(repeat string))

(defvar-local pelide-view--original nil
  "Buffer-local stash of the pre-toggle source, used by `pelide-view-toggle-in-place'.")

(defun pelide-view--run (text)
  "Pipe TEXT through `pelide-view-command'; return its stdout as a string."
  (with-temp-buffer
    (insert text)
    (let ((exit-code (apply #'call-process-region
                             (point-min) (point-max)
                             pelide-view-command t t nil
                             pelide-view-command-args)))
      (unless (zerop exit-code)
        (error "%s exited %s: %s" pelide-view-command exit-code (buffer-string)))
      (buffer-string))))

;;;###autoload
(defun pelide-view-region-or-buffer ()
  "Shell the region (or whole buffer) out to PELIDE; show the result read-only
in a `*PELIDE View*' side window. Non-destructive -- source buffer is untouched."
  (interactive)
  (let* ((text (if (use-region-p)
                    (buffer-substring-no-properties (region-beginning) (region-end))
                  (buffer-string)))
         (mode major-mode)
         (result (pelide-view--run text))
         (out-buf (get-buffer-create "*PELIDE View*")))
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
(defun pelide-view-toggle-in-place ()
  "Toggle the CURRENT buffer's text between source and PELIDE's condensed view.
Destructive: only safe if you don't edit while in the condensed view --
PELIDE is not assumed invertible, so toggling back just restores the stashed
original, discarding any edits made to the condensed text."
  (interactive)
  (if pelide-view--original
      (let ((orig pelide-view--original)
            (modified (buffer-modified-p)))
        (setq pelide-view--original nil)
	(setq buffer-read-only nil)
        (erase-buffer)
        (insert orig)
        (set-buffer-modified-p modified))
    (let ((orig (buffer-string))
          (modified (buffer-modified-p)))
      (erase-buffer)
      (insert (pelide-view--run orig))
      (setq buffer-read-only t)
      (setq pelide-view--original orig)
      (set-buffer-modified-p modified))))

(global-set-key (kbd "C-c p v") #'pelide-view-region-or-buffer)
(global-set-key (kbd "C-c p t") #'pelide-view-toggle-in-place)

(setq pelide-view-command "~/projects/rebol/pelide")

(provide 'pelide-view)
