let s:root = fnamemodify(expand('<sfile>:p:h'), ':h')
execute 'set runtimepath^=' . fnameescape(s:root)
set encoding=utf-8
runtime plugin/weavon.vim

let s:failures = 0

function! s:log(message) abort
  if $WEAVON_VIM_TEST_LOG !=# ''
    call writefile([a:message], $WEAVON_VIM_TEST_LOG, 'a')
  else
    echomsg a:message
  endif
endfunction

function! s:check(name, ok) abort
  call s:log((a:ok ? 'ok ' : 'not ok ') . a:name)
  if !a:ok
    let s:failures += 1
  endif
endfunction

function! s:same(a, b) abort
  return string(a:a) ==# string(a:b)
endfunction

function! s:message_text() abort
  redir => l:text
  silent messages
  redir END
  return l:text
endfunction

let g:calls = []

function! weavon#run(args, opts, on_exit) abort
  call add(g:calls, {'args': a:args, 'opts': a:opts, 'on_exit': a:on_exit})
endfunction

function! s:last() abort
  return g:calls[-1]
endfunction

function! s:answer(result) abort
  call call(s:last().on_exit, [a:result])
endfunction

let s:folder = fnamemodify(tempname(), ':h') . '/vim-weavon-test'
call mkdir(s:folder, 'p')
execute 'file ' . fnameescape(s:folder . '/notes.md')
let s:name = getbufinfo(bufnr('%'))[0].name
set filetype=markdown
call setline(1, ['# A', '', 'text'])
set nomodified

let s:src = weavon#source(bufnr('%'))
call s:check('source reads a saved buffer by path', s:same(s:src.args, [s:name]))
call s:check('source uses no standard input for a saved buffer', s:src.stdin is v:null)
call s:check('source runs in the folder of the file', s:src.cwd ==# fnamemodify(s:name, ':h'))
call s:check('the plugin installs the save hook', exists('#weavon#BufWritePost'))
call s:check('the plugin installs the preview commands',
      \ exists(':WeavonPreview') == 2 && exists(':WeavonPreviewStop') == 2)

set modified
let s:src = weavon#source(bufnr('%'))
call s:check('source sends a modified buffer on standard input',
      \ s:same(s:src.args, ['-f', 'markdown', '-']) && s:src.stdin ==# "# A\n\ntext\n")
set nomodified

call weavon#convert('pdf', '')
call s:check('convert writes a PDF with the embedded engine', s:same(s:last().args,
      \ [s:name, '-t', 'pdf', '-o', weavon#output_path(s:name, 'pdf', ''), '--pdf-engine=embedded']))
call s:check('convert runs in the folder of the file', s:last().opts.cwd ==# fnamemodify(s:name, ':h'))

let g:weavon_pdf_args = ['-V', 'pdf-css=print.css', '--pdf-preset=report']
call weavon#convert('pdf', '')
call s:check('convert passes the PDF style arguments', s:same(s:last().args[-3:],
      \ ['-V', 'pdf-css=print.css', '--pdf-preset=report']))
unlet g:weavon_pdf_args

let g:weavon_pdf_args = ['--pdf-engine=weasyprint', '--pdf-engine', 'x', '--pdf-preset=book']
call weavon#convert('pdf', '')
call s:check('convert keeps the embedded engine', s:same(s:last().args[-2:],
      \ ['--pdf-engine=embedded', '--pdf-preset=book']))
unlet g:weavon_pdf_args

call weavon#preview(0, '')
call s:check('preview starts the live server on a free port', s:same(s:last().args,
      \ ['preview', s:name, '--format', 'html', '--port', '0', '--open']))
call s:check('preview runs in the folder of the file',
      \ s:last().opts.cwd ==# fnamemodify(s:name, ':h'))

call weavon#preview(0, 'pdf')
call s:check('preview accepts the PDF format', s:same(s:last().args,
      \ ['preview', s:name, '--format', 'pdf', '--port', '0', '--open']))

let g:weavon_preview_port = 9000
let g:weavon_preview_open = 0
let g:weavon_preview_args = ['-f', 'markdown+x_diagrams']
call weavon#preview(0, 'slides')
call s:check('preview passes its options and extra arguments', s:same(s:last().args,
      \ ['preview', s:name, '--format', 'slides', '--port', '9000',
      \  '-f', 'markdown+x_diagrams']))
unlet g:weavon_preview_port g:weavon_preview_open g:weavon_preview_args

let s:count = len(g:calls)
call weavon#preview(0, 'nope')
call s:check('preview refuses an unknown format',
      \ len(g:calls) == s:count && s:message_text() =~# 'preview format')

set modified
call weavon#preview(0, '')
call s:check('preview warns about unsaved changes', s:message_text() =~# 'unsaved changes')
set nomodified

call s:check('preview completion offers the formats',
      \ s:same(weavon#complete_preview('p', 'WeavonPreview p', 15), ['pdf']))

call setline(1, '# Changed')
set modified
WeavonPreview! html
call s:check('preview! writes the buffer first',
      \ readfile(s:name)[0] ==# '# Changed' && !&modified)
call setline(1, ['# A', '', 'text'])
set nomodified
call weavon#preview_stop()
call s:check('preview_stop is safe when no server runs', 1)

call s:check('preview request writes a JSON POST',
      \ weavon#preview_request('/sync', '{"line":3}', 8765) ==#
      \ "POST /sync HTTP/1.1\r\nHost: 127.0.0.1:8765\r\nContent-Type: application/json\r\nContent-Length: 10\r\nConnection: close\r\n\r\n{\"line\":3}")

let [s:events, s:rest] = weavon#preview_sse_events(
      \ "event: cursor\ndata: {\"line\":3}\n\nevent: cursor\ndata: {\"line\":4}\n\npartial")
call s:check('preview SSE keeps complete events',
      \ len(s:events) == 2 && s:events[0].event ==# 'cursor'
      \ && s:events[1].data ==# '{"line":4}' && s:rest ==# 'partial')
let [s:events, s:rest] = weavon#preview_sse_events(
      \ "event: cursor\r\ndata: a\r\ndata: b\r\n\r\n")
call s:check('preview SSE joins data lines and accepts CRLF',
      \ len(s:events) == 1 && s:events[0].data ==# "a\nb" && s:rest ==# '')

call s:check('the plugin installs the preview sync command', exists(':WeavonPreviewSync') == 2)
call s:check('the plugin installs cursor sync', exists('#weavon#CursorMoved') == 1)
call weavon#preview_sync(1)
call s:check('preview sync is safe when no server runs', 1)

set modified
call weavon#convert('html', '')
call s:check('convert sends a modified buffer on standard input', s:same(s:last().args,
      \ ['-f', 'markdown', '-', '-t', 'html', '-o', weavon#output_path(s:name, 'html', ''), '-s'])
      \ && s:last().opts.stdin ==# "# A\n\ntext\n")
set nomodified

set modified
call weavon#diff('old.md', '', '')
call s:check('diff gives the format of the unsaved text with --from-new', s:same(s:last().args,
      \ ['diff', fnamemodify('old.md', ':p'), '--from-new', 'markdown', '-',
      \  '-t', 'html', '-o', weavon#output_path(s:name, 'html', '.diff'), '-s']))
set nomodified

execute 'cd ' . fnameescape(s:folder)
call mkdir(s:folder . '/elsewhere', 'p')
cd elsewhere
call weavon#convert('html', 'out.html')
call s:check('convert writes a relative output in the folder of Vim',
      \ fnamemodify(s:last().args[-2], ':h') ==# getcwd()
      \ && fnamemodify(s:last().args[-2], ':t') ==# 'out.html')
call weavon#diff('old.md', '', 'red.html')
call s:check('diff writes a relative output in the folder of Vim',
      \ fnamemodify(s:last().args[-2], ':h') ==# getcwd()
      \ && fnamemodify(s:last().args[-2], ':t') ==# 'red.html')
execute 'cd ' . fnameescape(s:folder)

set filetype=rst
let s:count = len(g:calls)
call weavon#fmt(0)
call s:check('fmt refuses a buffer that is not Markdown',
      \ len(g:calls) == s:count && s:message_text() =~# 'Markdown')
set filetype=markdown

call s:check('output_path puts the output next to the source',
      \ weavon#output_path('notes.md', 'html', '') ==# 'notes.html')
call s:check('output_path never returns the source file',
      \ weavon#output_path('notes.md', 'md', '') ==# 'notes.out.md')
call s:check('completion offers the formats of the first word',
      \ s:same(weavon#complete_convert('ht', 'WeavonConvert ht', 16), ['html']))

let s:items = weavon#to_quickfix([
      \ {'code': 'W001', 'severity': 'warning', 'message': 'skip', 'help': 'use H2',
      \  'location': {'start_line': 3, 'start_col': 5, 'end_line': 3, 'end_col': 6}},
      \ {'code': 'E1', 'severity': 'error', 'message': 'bad',
      \  'location': {'start_line': 1, 'start_col': 1}},
      \ ])
call s:check('to_quickfix keeps the position', s:items[0].lnum == 3 && s:items[0].col == 5
      \ && s:items[0].end_lnum == 3 && s:items[0].end_col == 6)
call s:check('to_quickfix keeps the code and the help', s:items[0].text ==# "skip\nuse H2")
call s:check('to_quickfix maps the severity', s:items[0].type ==# 'W' && s:items[1].type ==# 'E')

call weavon#lint(0, 0)
call s:check('lint asks for JSON and never fails', s:same(s:last().args,
      \ ['lint', '--diagnostics=json', '--fail-on', 'never', s:name]))
call s:answer({'code': 0, 'stderr': '', 'stdout':
      \ '[{"code":"W001","severity":"warning","message":"skip","location":{"start_line":3,"start_col":5,"end_line":3,"end_col":6}}]'})
call s:check('lint places a sign', !empty(sign_getplaced(bufnr('%'), {'group': 'weavon'})[0].signs))

call weavon#lint(0, 1)
call s:answer({'code': 0, 'stderr': '', 'stdout': '[]'})
call s:check('lint with no findings opens no quickfix list', empty(getqflist()))

call weavon#lint(0, 1)
call s:answer({'code': 0, 'stderr': '', 'stdout':
      \ '[{"code":"E1","severity":"error","message":"bad","location":{"start_line":1,"start_col":1}}]'})
call s:check('lint with a finding fills the quickfix list',
      \ len(getqflist()) == 1 && getqflist()[0].lnum == 1)
cclose

call weavon#lint(0, 0)
call s:answer({'code': 1, 'stderr': 'bad input', 'stdout': ''})
call s:check('lint reports a failed run', s:message_text() =~# 'bad input')

call weavon#fmt(0)
call s:check('fmt sends the buffer on standard input', s:last().opts.stdin ==# "# A\n\ntext\n")
call s:answer({'code': 0, 'stderr': '', 'stdout': "# A\n\ntext\nmore\n"})
call s:check('fmt replaces the buffer', s:same(getline(1, '$'), ['# A', '', 'text', 'more']))

call weavon#fmt(0)
call setline(1, 'changed while running')
call s:answer({'code': 0, 'stderr': '', 'stdout': "# New\n"})
call s:check('fmt keeps edits made while it runs', getline(1) ==# 'changed while running')

let s:count = len(g:calls)
call weavon#convert('nope', '')
call s:check('convert refuses an unknown format',
      \ len(g:calls) == s:count && s:message_text() =~# 'nope')

call mkdir(s:folder . '/rel/Inbox', 'p')
call writefile(['# Rel', '', 'text'], s:folder . '/rel/Inbox/rel.md')
execute 'cd ' . fnameescape(s:folder . '/rel')
execute 'edit! ' . fnameescape('Inbox/rel.md')
let s:relbuf = bufnr('%')
execute 'cd ' . fnameescape(s:folder)
let s:relsrc = weavon#source(s:relbuf)
call s:check('source finds a relative buffer name after :cd',
      \ filereadable(s:relsrc.args[0]) && isdirectory(s:relsrc.cwd))
execute 'bunload ' . s:relbuf
let s:unloaded = weavon#source(s:relbuf)
call s:check('source finds an unloaded buffer after :cd',
      \ filereadable(fnamemodify(s:unloaded.cwd, ':p') . fnamemodify(s:unloaded.args[0], ':t'))
      \ && s:unloaded.args[0] ==# fnamemodify(s:unloaded.args[0], ':p'))
execute 'buffer ' . s:relbuf
call setbufvar(s:relbuf, '&filetype', 'markdown')
let s:count = len(g:calls)
call weavon#fmt(s:relbuf)
call s:check('fmt runs in the folder of a relative buffer',
      \ len(g:calls) == s:count + 1 && isdirectory(s:last().opts.cwd))
bwipeout!

call weavon#setup({'cmd': 'weavon-custom', 'lint_on_save': 0,
      \ 'pdf_args': ['--pdf-preset=book']})
call s:check('setup changes the program and removes the save hook',
      \ g:weavon_cmd ==# 'weavon-custom' && !exists('#weavon#BufWritePost'))
call s:check('setup sets the PDF style arguments',
      \ s:same(g:weavon_pdf_args, ['--pdf-preset=book']))

enew
let s:count = len(g:calls)
call weavon#preview(0, '')
call s:check('preview needs a file name',
      \ len(g:calls) == s:count && s:message_text() =~# 'save the buffer')

function! s:wait(Ready, ms) abort
  let start = reltime()
  while !a:Ready() && reltimefloat(reltime(start)) * 1000.0 < a:ms
    sleep 20m
  endwhile
  return a:Ready()
endfunction

function! s:log_lines(path) abort
  return filereadable(a:path) ? readfile(a:path) : []
endfunction

function! s:logged(path, pattern) abort
  return !empty(filter(s:log_lines(a:path), {_, line -> line =~# a:pattern}))
endfunction

if has('unix') && executable('python3')
  execute 'source ' . fnameescape(s:root . '/autoload/weavon.vim')
  let s:sid = getscriptinfo({'name': 'vim-weavon/autoload/weavon.vim'})[0].sid
  let g:weavon_cmd = s:root . '/tests/fake_preview.py'
  let g:weavon_preview_open = 0
  let g:weavon_preview_sync = 1
  let g:weavon_preview_args = []
  let s:log_file = s:folder . '/preview.log'
  let $WEAVON_FAKE_LOG = s:log_file
  call writefile(['# Live', '', 'one', 'two', 'three', 'four', 'five'], s:folder . '/live.md')
  execute 'edit! ' . fnameescape(s:folder . '/live.md')

  let s:foreign_log = s:folder . '/foreign.log'
  let s:foreign_err = []
  let s:foreign = job_start([g:weavon_cmd, 'preview', 'other.md', '--port', '0'], {
        \ 'env': {'WEAVON_FAKE_LOG': s:foreign_log},
        \ 'err_cb': {channel, message -> add(s:foreign_err, message)},
        \ })
  call s:wait({-> !empty(s:foreign_err)}, 5000)
  let s:foreign_port = str2nr(matchstr(get(s:foreign_err, 0, ''), ':\zs\d\+\ze/$'))

  messages clear
  let g:weavon_preview_port = s:foreign_port
  call weavon#preview(0, '')
  call s:wait({-> s:message_text() =~# 'Address already in use'}, 5000)
  sleep 600m
  call s:check('preview reports a port that another program holds',
        \ s:foreign_port > 0 && s:message_text() =~# 'Address already in use')
  call s:check('a failed preview prints no preview URL', s:message_text() !~# 'preview at')
  call s:check('a failed preview never contacts the program on the port',
        \ s:log_lines(s:foreign_log) ==# ['argv preview other.md --port 0'])
  unlet g:weavon_preview_port

  messages clear
  call delete(s:log_file)
  call weavon#preview(0, '')
  call s:wait({-> s:logged(s:log_file, '^GET /cursor/events$')}, 5000)
  let s:bound = str2nr(matchstr(s:message_text(), 'preview at http://127\.0\.0\.1:\zs\d\+\ze/'))
  call s:check('preview asks weavon for a free port',
        \ s:logged(s:log_file, '^argv preview .*live\.md --format html --port 0$'))
  call s:check('preview prints the URL that weavon bound',
        \ s:bound > 0 && s:bound != s:foreign_port)
  call s:check('preview opens the event stream of its own server',
        \ s:logged(s:log_file, '^GET /cursor/events$')
        \ && s:log_lines(s:foreign_log) ==# ['argv preview other.md --port 0'])
  call s:check('a preview cursor event moves the Vim cursor', s:wait({-> line('.') == 2}, 3000))

  sleep 500m
  for s:line in range(3, 7)
    call weavon#preview_sync(s:line)
    sleep 200m
  endfor
  call s:check('preview keeps each sync open until the server answers', s:wait({-> s:logged(s:log_file,
        \ '^POST /sync {"line":7}$')}, 3000)
        \ && len(filter(s:log_lines(s:log_file), {_, line -> line =~# '^POST /sync {"line":[3-7]}$'})) == 5)

  call writefile([], s:log_file . '.exit')
  call s:check('preview closes the event stream when weavon exits',
        \ s:wait({-> s:logged(s:log_file, '^stream ')}, 6000)
        \ && s:logged(s:log_file, '^stream closed by vim$'))
  call delete(s:log_file . '.exit')

  call weavon#preview_stop()
  let s:channel = job_getchannel(s:foreign)
  try
    call call(printf('<SNR>%d_preview_on_sse', s:sid), [s:channel, "event: cursor\n\n"])
    call call(printf('<SNR>%d_preview_sse_closed', s:sid), [s:channel])
    call s:check('a late event stream callback after the preview stops is ignored', 1)
  catch
    call s:check('a late event stream callback after the preview stops is ignored: ' . v:exception, 0)
  endtry

  call delete(s:log_file)
  call weavon#preview(0, '')
  call s:wait({-> s:logged(s:log_file, '^GET /cursor/events$')}, 5000)
  bwipeout!
  call s:check('wiping out the buffer stops its preview',
        \ s:wait({-> s:logged(s:log_file, '^stopped$')}, 3000))

  call job_stop(s:foreign)
else
  call s:log('ok # skip because the preview server tests need Unix and python3')
endif

call delete(s:folder, 'rf')

if s:failures > 0
  cquit 1
endif
qall!
