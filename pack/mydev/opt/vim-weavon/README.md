# vim-weavon

This plugin brings Weavon into Vim. You can convert the buffer to many output formats, write a PDF with no TeX installed, see lint findings as signs and quickfix entries, format Markdown, and write a redline of two versions of a document.

You can also find text that tells an AI model what to do, build a project, open a Weavon address, and run a live preview server.

The plugin needs Vim 8.2 or later with the `+job` and `+channel` features and the `weavon` program on the PATH. It has no dependencies beyond Vim. It needs `encoding` set to `utf-8`, which Vim does by default on most systems. Each command passes file names to `weavon` as separate arguments with `job_start`, so a file name with spaces or quotes always works.

## Install

The plugin lives in the `plugins/vim-weavon` folder of the Weavon repository. Do not add `weavon/weavon` with vim-plug, because vim-plug clones the whole Weavon repository into its plugin folder. Add only the `plugins/vim-weavon` folder to the runtime path with a Vim package, or copy it into `~/.vim/pack/weavon/start/`.

With Vim 8 packages, make a link in the pack folder.

```sh
mkdir -p ~/.vim/pack/weavon/start
ln -s /path/to/weavon/plugins/vim-weavon ~/.vim/pack/weavon/start/vim-weavon
```

For an optional package under `pack/weavon/opt/`, load it with this condition.

```vim
if !has('nvim') && v:version >= 802 && has('job') && has('channel')
  packadd! vim-weavon
endif
```

Set `encoding` to `utf-8` before you load the plugin, because the plugin refuses to start with another encoding.

## Commands

| Command | What it does |
| --- | --- |
| `:WeavonConvert [format] [output]` | Converts the buffer. With no format, it asks for one. |
| `:WeavonPdf [output]` | Writes a PDF with the built-in engine. |
| `:WeavonLint` | Checks the buffer, shows each finding as a sign and in the quickfix list. |
| `:WeavonFmt` | Rewrites the Markdown buffer in the canonical Weavon form. |
| `:WeavonDiff {other_file} [format] [output]` | Compares the older file with the buffer and writes an HTML redline. The format can also be `docx`, `pdf` or `criticmarkup`. |
| `:WeavonCheck` | Runs `weavon check --checks injection`, shows each finding as a sign and opens the quickfix list. |
| `:WeavonBuild [options]` | Runs `weavon build` in the current folder, which builds each target of `weavon.yaml`. The options go to `weavon build`, for example `--target pdf`. |
| `:WeavonOpen {address} [sha256]` | Opens the file of an address such as `notes.md#b12`, `report.pdf#p3` or `book.xlsx#Sales/A1:F40`. For a text file, the cursor moves to the start of the block. If the server gives no location, the cursor moves to the start of the file. |
| `:WeavonPreview [format]` | Starts the live preview server for the current file. The format is `html` (the default), `pdf` or `slides`. |
| `:WeavonPreview! [format]` | Writes the buffer first, then starts the preview. |
| `:WeavonPreviewStop` | Stops the preview server. |
| `:WeavonPreviewSync` | Turns the bidirectional preview sync on or off. |

The output goes next to the source file, for example `notes.md` gives `notes.html`. A relative output name that you give starts at the current folder of Vim, as for `:write`. A buffer with unsaved changes works too, because the plugin sends the text of the buffer to `weavon`.

An address can have the SHA-256 of its file after it, as `weavon mcp` gives it in `revision.source_sha256`. Then `:WeavonOpen` opens the file only when the file has that SHA-256, and else shows `E_ADDRESS_STALE`. A relative path is in the current folder.

## Options

Set these in your `vimrc` before the plugin loads. The defaults are shown.

```vim
let g:weavon_cmd = 'weavon'          " the program to run
let g:weavon_lint_on_save = 1        " check Markdown, reStructuredText, Org, LaTeX and HTML after each write
let g:weavon_pdf_args = []           " extra arguments for every PDF conversion
let g:weavon_preview_args = []       " extra arguments for :WeavonPreview, for example ['-f', 'markdown+x_diagrams']
let g:weavon_preview_port = 0        " the local port of the preview server, 0 for a free port
let g:weavon_preview_open = 1        " open the preview in the browser
let g:weavon_preview_sync = 1        " sync the Vim cursor and window with the preview
```

To change the options after the plugin loads, call `weavon#setup()`.

```vim
call weavon#setup({'cmd': '/opt/weavon/bin/weavon', 'lint_on_save': 0})
```

## Live preview

`:WeavonPreview` runs `weavon preview` for the current file in the background and opens the browser. The preview reloads when you save the file. Use `:WeavonPreview!` to write the buffer first, and `:WeavonPreviewStop` to stop the server. The server also stops when you wipe out the buffer.

```vim
:WeavonPreview
:WeavonPreview pdf
:WeavonPreview! slides
:WeavonPreviewSync
:WeavonPreviewStop
```

With `g:weavon_preview_sync` on (1 by default), a cursor move or window scroll in Vim scrolls the preview, and a preview scroll or Alt+Click moves the Vim window or cursor. `:WeavonPreviewSync` toggles it.

The port is `g:weavon_preview_port`. The default 0 lets `weavon preview` choose a free port, and the plugin connects only to the address that the server reports. Set a port when you want a fixed address. If that port is in use, the plugin shows the error of `weavon preview` and does not connect. `g:weavon_preview_open` (1 by default) controls the browser. `g:weavon_preview_args` passes extra arguments to `weavon preview`. For example, Mermaid diagrams need the `x_diagrams` extension.

```vim
let g:weavon_preview_args = ['-f', 'markdown+x_diagrams']
```

## PDF styles

`:WeavonPdf` only chooses PDF output. All PDF options go in one place, `g:weavon_pdf_args`, with the same arguments you would give `weavon`. The plugin reserves `--pdf-engine`. `:WeavonPdf` always uses the embedded engine, so an entry for it in `g:weavon_pdf_args` is ignored.

```vim
let g:weavon_pdf_args = [
      \ '--pdf-preset=article',
      \ '-V', 'pdf-css=C:/styles/print.css',
      \ ]
```

`print.css` holds the page size, margins, fonts, page numbers and page breaks. Copy this one to start.

```css
@page {
  size: A4;
  margin: 22mm 20mm;
  @bottom-center {
    content: "Page " counter(page) " of " counter(pages);
    font-size: 9pt;
  }
}

h1 {
  break-before: page;
}
```

Change the CSS and run `:WeavonPdf` again. You do not need to save the Markdown file, because the plugin sends the current buffer to Weavon.

A relative `pdf-css` path starts at the folder of the Markdown file, because the plugin runs Weavon in that folder. An absolute path works from any folder.

### Ready-made layouts

A preset sets the paper size, font size, margins and page numbers for you. Add it to the same list.

```vim
let g:weavon_pdf_args = ['--pdf-preset=report']
```

The presets are `article`, `report`, `book`, `letter`, `resume` and `slides`. You can combine a preset and CSS in one list.

```vim
let g:weavon_pdf_args = ['--pdf-preset=report', '-V', 'pdf-css=C:/styles/print.css']
```

### Use another font

Weavon bundles Latin fonts. To use another font, add `mainfont` to `g:weavon_pdf_args`. For Chinese text, add `CJKmainfont` to the same list.

```vim
let g:weavon_pdf_args = [
      \ '-V', 'mainfont=C:/fonts/Inter.ttf',
      \ '-V', 'CJKmainfont=C:/Windows/Fonts/msyh.ttc#0',
      \ ]
```

### When the style does not change

- Run `:WeavonPdf` on a named file first. A relative CSS path starts at the file folder.
- Check that the path in `pdf-css` points to the CSS file.
- Save the CSS as UTF-8 without a BOM. Some Windows tools add a BOM, and Weavon then ignores the stylesheet.
- Run `weavon` from a terminal with the same options to read its warning or error.

## Test

The tests run with the Vim program that you already have.

```sh
vim -Nu NONE -es -S plugins/vim-weavon/tests/test_weavon.vim
```

Set `WEAVON_VIM_TEST_LOG` to a file to keep the output.
