" the program to run
let g:weavon_cmd = 'c:/Apps/weavon/target/dist/weavon.exe'
" check Markdown, reStructuredText, Org, LaTeX and HTML after each write
let g:weavon_lint_on_save = 1
" The presets are `article`, `report`, `book`, `letter`, `resume` and `slides`.
let g:weavon_pdf_args = ['--pdf-preset=article']
" You can combine a preset with your own CSS.
let g:weavon_pdf_args += ['-V', 'pdf-css=' . g:viminit . 'tools/weavon/print.css']
" live preview: 0 lets weavon choose a free port, open the browser on :WeavonPreview
let g:weavon_preview_port = 0
let g:weavon_preview_open = 1
let g:weavon_preview_sync = 1
" Markdown previews also render Mermaid diagrams.
" Remove the -f entry if you preview another input format.
let g:weavon_preview_args = ['-f', 'markdown+x_diagrams']
