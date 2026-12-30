let s:save_cpo = &cpo
set cpo&vim

let s:input_formats = {
      \ 'markdown': 'markdown',
      \ 'rst': 'rst',
      \ 'org': 'org',
      \ 'tex': 'latex',
      \ 'plaintex': 'latex',
      \ 'html': 'html',
      \ }

let s:output_extensions = {
      \ 'html': 'html',
      \ 'pdf': 'pdf',
      \ 'docx': 'docx',
      \ 'latex': 'tex',
      \ 'epub': 'epub',
      \ 'odt': 'odt',
      \ 'pptx': 'pptx',
      \ 'commonmark': 'md',
      \ 'gfm': 'md',
      \ 'llm-markdown': 'md',
      \ 'rst': 'rst',
      \ 'typst': 'typ',
      \ 'plain': 'txt',
      \ }

let s:diff_extensions = {
      \ 'html': 'html',
      \ 'docx': 'docx',
      \ 'pdf': 'pdf',
      \ 'criticmarkup': 'md',
      \ 'markdown': 'md',
      \ 'json': 'json',
      \ }

let s:standalone = {'html': 1, 'latex': 1}
let s:checks = {
      \ 'lint': {
      \   'args': ['lint', '--diagnostics=json', '--fail-on', 'never'],
      \   'untitled': ['--no-check-files'],
      \   'sign_group': 'weavon',
      \   'title': 'weavon lint',
      \   'command': ':WeavonLint',
      \   'clean': 'Weavon found no problems.',
      \ },
      \ 'injection': {
      \   'args': ['check', '--checks', 'injection', '--format', 'json', '--fail-on', 'never'],
      \   'untitled': [],
      \   'sign_group': 'weavon-injection',
      \   'title': 'weavon check --checks injection',
      \   'command': ':WeavonCheck',
      \   'clean': 'Weavon found no prompt injection.',
      \ },
      \ }
let s:signs_ready = 0
let s:engine_warned = 0
let s:preview_job = 0
let s:preview_token = 0
let s:preview_stopping = 0
let s:preview_buffer = 0
let s:preview_port = 0
let s:preview_stderr = ''
let s:preview_sse = 0
let s:preview_sse_buffer = ''
let s:preview_sse_ready = 0
let s:preview_send_timer = -1
let s:preview_connect_timer = -1
let s:preview_pending = 0
let s:preview_suppress_until = 0.0

function! s:notify(message, hl) abort
  execute 'echohl ' . (a:hl ==# '' ? 'None' : a:hl)
  echomsg 'Weavon: ' . a:message
  echohl None
endfunction

function! s:error(message) abort
  call s:notify(a:message, 'ErrorMsg')
endfunction

function! s:cmd() abort
  return get(g:, 'weavon_cmd', 'weavon')
endfunction

function! weavon#formats() abort
  return sort(keys(s:output_extensions))
endfunction

function! weavon#input_formats() abort
  return copy(s:input_formats)
endfunction

function! weavon#output_extensions() abort
  return copy(s:output_extensions)
endfunction

function! s:buf_file(buf) abort
  let info = getbufinfo(a:buf)
  return empty(info) ? '' : info[0].name
endfunction

function! weavon#source(buf) abort
  let file = s:buf_file(a:buf)
  let from = get(s:input_formats, getbufvar(a:buf, '&filetype'), '')
  let cwd = file !=# '' ? fnamemodify(file, ':h') : getcwd()
  if file ==# '' || getbufvar(a:buf, '&modified')
    let args = from !=# '' ? ['-f', from, '-'] : ['-']
    let text = join(getbufline(a:buf, 1, '$'), "\n") . "\n"
    return {'args': args, 'stdin': text, 'cwd': cwd, 'file': file}
  endif
  return {'args': [file], 'stdin': v:null, 'cwd': cwd, 'file': file}
endfunction

function! s:on_stderr(state, message) abort
  call add(a:state.stderr, a:message)
  if type(a:state.on_stderr) == v:t_func
    call call(a:state.on_stderr, [a:message])
  endif
endfunction

function! s:finish(state, code) abort
  if a:state.done
    return
  endif
  let a:state.done = 1
  call call(a:state.on_exit, [{
        \ 'code': a:code,
        \ 'stdout': join(a:state.stdout, ''),
        \ 'stderr': join(a:state.stderr, ''),
        \ }])
endfunction

function! weavon#run(args, opts, on_exit) abort
  if !executable(s:cmd())
    call s:error(printf('Weavon could not start %s. Install weavon or set g:weavon_cmd.', s:cmd()))
    return 0
  endif
  let cmd = [s:cmd()] + a:args
  let state = {'stdout': [], 'stderr': [], 'on_exit': a:on_exit, 'done': 0,
        \ 'on_stderr': get(a:opts, 'on_stderr', v:null)}
  let options = {
        \ 'cwd': a:opts.cwd,
        \ 'out_mode': 'raw',
        \ 'err_mode': 'raw',
        \ 'in_io': 'pipe',
        \ 'in_mode': 'raw',
        \ 'out_cb': {channel, message -> add(state.stdout, message)},
        \ 'err_cb': {channel, message -> s:on_stderr(state, message)},
        \ 'exit_cb': {job, code -> s:finish(state, code)},
        \ }
  try
    let job = job_start(cmd, options)
  catch
    call s:error(printf('Weavon could not start %s. Install weavon or set g:weavon_cmd. %s',
          \ s:cmd(), v:exception))
    return 0
  endtry
  if job_status(job) ==# 'fail'
    call s:error(printf('Weavon could not start %s. Install weavon or set g:weavon_cmd.', s:cmd()))
    return 0
  endif
  let channel = job_getchannel(job)
  if type(a:opts.stdin) == type('') && a:opts.stdin !=# ''
    call ch_sendraw(channel, a:opts.stdin)
  endif
  call ch_close_in(channel)
  return job
endfunction

function! s:failed(result) abort
  let text = trim(a:result.stderr !=# '' ? a:result.stderr : a:result.stdout)
  if text ==# ''
    let text = printf('weavon stopped with exit code %d.', a:result.code)
  endif
  call s:error(text)
endfunction

function! weavon#output_path(file, ext, suffix) abort
  let suffix = type(a:suffix) == type('') ? a:suffix : ''
  let stem = a:file !=# '' ? fnamemodify(a:file, ':r') : getcwd() . '/untitled'
  let out = printf('%s%s.%s', stem, suffix, a:ext)
  if out ==# a:file
    let out = printf('%s.out.%s', stem, a:ext)
  endif
  return out
endfunction

function! s:wrote(out) abort
  call s:notify(printf('Weavon wrote %s.', fnamemodify(a:out, ':~:.')), '')
endfunction

let s:quickfix_types = {'error': 'E', 'warning': 'W', 'info': 'I', 'note': 'I', 'help': 'N'}

function! weavon#to_quickfix(findings) abort
  let items = []
  for finding in a:findings
    let loc = get(finding, 'location', {})
    if type(loc) != type({})
      let loc = {}
    endif
    let start_line = get(loc, 'start_line', 1)
    let start_col = get(loc, 'start_col', 1)
    let lnum = type(start_line) == v:t_number && start_line > 0 ? start_line : 1
    let col = type(start_col) == v:t_number && start_col > 0 ? start_col : 1
    let end_line = get(loc, 'end_line', lnum)
    let end_col_raw = get(loc, 'end_col', col)
    let end_lnum = type(end_line) == v:t_number && end_line >= lnum ? end_line : lnum
    let end_col = type(end_col_raw) == v:t_number && end_col_raw >= col ? end_col_raw : col
    let message = get(finding, 'message', '')
    let help = get(finding, 'help', v:null)
    if type(help) == type('') && help !=# ''
      let message .= "\n" . help
    endif
    let item = {
          \ 'lnum': lnum,
          \ 'col': col,
          \ 'end_lnum': end_lnum,
          \ 'end_col': end_col,
          \ 'type': get(s:quickfix_types, get(finding, 'severity', ''), 'W'),
          \ 'text': message,
          \ 'module': 'weavon',
          \ }
    let code = get(finding, 'code', '')
    if type(code) == type('') && code !=# ''
      let item.user_data = {'code': code}
    endif
    call add(items, item)
  endfor
  return items
endfunction

function! s:define_signs() abort
  if s:signs_ready || !exists('*sign_define')
    return
  endif
  call sign_define('weavonError', {'text': 'E>', 'texthl': 'ErrorMsg'})
  call sign_define('weavonWarning', {'text': 'W>', 'texthl': 'WarningMsg'})
  call sign_define('weavonInfo', {'text': 'I>', 'texthl': 'Question'})
  call sign_define('weavonNote', {'text': 'N>', 'texthl': 'Title'})
  let s:signs_ready = 1
endfunction

function! s:show_signs(buf, items, group) abort
  if !exists('*sign_place') || !bufloaded(a:buf)
    return
  endif
  call s:define_signs()
  if exists('*sign_unplace')
    call sign_unplace(a:group, {'buffer': a:buf})
  endif
  let names = {'E': 'weavonError', 'W': 'weavonWarning', 'I': 'weavonInfo', 'N': 'weavonNote'}
  for item in a:items
    call sign_place(0, a:group, get(names, item.type, 'weavonWarning'), a:buf, {'lnum': item.lnum})
  endfor
endfunction

function! s:on_check(name, buf, open, tick, run, result) abort
  if !bufloaded(a:buf) || getbufvar(a:buf, 'weavon_' . a:name . '_run') != a:run
    return
  endif
  let pending_key = 'weavon_' . a:name . '_pending_open'
  let should_open = a:open || getbufvar(a:buf, pending_key, 0)
  call setbufvar(a:buf, pending_key, 0)
  let check = s:checks[a:name]
  if getbufvar(a:buf, 'changedtick') != a:tick
    if should_open
      call s:notify(printf('The buffer changed while %s ran. Run %s again.', check.title, check.command), 'WarningMsg')
    endif
    return
  endif
  if a:result.code != 0
    return s:failed(a:result)
  endif
  let text = a:result.stdout !=# '' ? a:result.stdout : '[]'
  try
    let findings = json_decode(text)
  catch
    return s:error(printf('%s printed text that is not JSON.', check.title))
  endtry
  if type(findings) != type([])
    return
  endif
  let items = weavon#to_quickfix(findings)
  for item in items
    let item.bufnr = a:buf
  endfor
  call s:show_signs(a:buf, items, check.sign_group)
  if should_open
    if empty(items)
      call s:notify(check.clean, '')
    else
      call setqflist([], ' ', {'title': check.title, 'items': items})
      copen
    endif
  endif
endfunction

function! weavon#check(name, buf, open) abort
  let check = s:checks[a:name]
  let buf = a:buf <= 0 ? bufnr('%') : a:buf
  let src = weavon#source(buf)
  let args = copy(check.args)
  if src.file ==# ''
    call extend(args, check.untitled)
  endif
  call extend(args, src.args)
  let key = 'weavon_' . a:name . '_run'
  let run = getbufvar(buf, key, 0) + 1
  call setbufvar(buf, key, run)
  if a:open
    call setbufvar(buf, 'weavon_' . a:name . '_pending_open', 1)
  endif
  call weavon#run(args, src, function('s:on_check', [a:name, buf, a:open, getbufvar(buf, 'changedtick'), run]))
endfunction

function! weavon#lint(buf, open) abort
  call weavon#check('lint', a:buf, a:open)
endfunction

function! s:on_build(result) abort
  if a:result.code != 0
    return s:failed(a:result)
  endif
  let text = trim(a:result.stderr !=# '' ? a:result.stderr : a:result.stdout)
  let lines = text ==# '' ? [] : split(text, "\n")
  let summary = empty(lines) ? '' : lines[-1]
  call s:notify(summary !=# '' ? summary : 'Weavon built the project.', '')
endfunction

function! weavon#build(args) abort
  call weavon#run(['build'] + a:args, {'cwd': getcwd(), 'stdin': v:null}, function('s:on_build'))
endfunction

function! weavon#open_external(file) abort
  let cmd = has('macunix') ? ['open', a:file]
        \ : has('win32') ? ['explorer', a:file]
        \ : ['xdg-open', a:file]
  try
    let job = job_start(cmd)
  catch
    call s:error(printf('Weavon could not open %s. %s', a:file, v:exception))
    return 0
  endtry
  if job_status(job) ==# 'fail'
    call s:error(printf('Weavon could not open %s.', a:file))
    return 0
  endif
  return 1
endfunction

function! weavon#open(text) abort
  call weavon#open#addressed(a:text)
endfunction

function! s:on_fmt(buf, text, tick, result) abort
  if a:result.code != 0
    return s:failed(a:result)
  endif
  if a:result.stdout ==# a:text || !bufloaded(a:buf)
    return
  endif
  if getbufvar(a:buf, 'changedtick') != a:tick
    call s:notify('The buffer changed while weavon fmt ran. Run :WeavonFmt again.', 'WarningMsg')
    return
  endif
  let formatted = split(substitute(a:result.stdout, "\n*$", '', ''), "\n", 1)
  if empty(formatted)
    let formatted = ['']
  endif
  let old_count = len(getbufline(a:buf, 1, '$'))
  let view = winbufnr(0) == a:buf ? winsaveview() : {}
  call setbufline(a:buf, 1, formatted)
  if old_count > len(formatted)
    call deletebufline(a:buf, len(formatted) + 1, '$')
  endif
  if !empty(view)
    call winrestview(view)
  endif
endfunction

function! weavon#fmt(buf) abort
  let buf = a:buf <= 0 ? bufnr('%') : a:buf
  if getbufvar(buf, '&filetype') !=# 'markdown'
    return s:error(':WeavonFmt formats only Markdown buffers.')
  endif
  let text = join(getbufline(buf, 1, '$'), "\n") . "\n"
  let file = s:buf_file(buf)
  let cwd = file !=# '' ? fnamemodify(file, ':h') : getcwd()
  let tick = getbufvar(buf, 'changedtick')
  call weavon#run(['fmt', '-'], {'stdin': text, 'cwd': cwd},
        \ function('s:on_fmt', [buf, text, tick]))
endfunction

function! s:now_ms() abort
  return reltimefloat(reltime()) * 1000.0
endfunction

function! s:preview_running() abort
  return type(s:preview_job) == v:t_job && job_status(s:preview_job) ==# 'run'
endfunction

function! weavon#preview_request(path, body, port) abort
  return printf("POST %s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s",
        \ a:path, a:port, strlen(a:body), a:body)
endfunction

function! weavon#preview_send(path, payload) abort
  if s:preview_port <= 0
    return 0
  endif
  let body = json_encode(a:payload)
  let request = weavon#preview_request(a:path, body, s:preview_port)
  try
    " Vim frees a channel without callbacks at once, before the server answers.
    let channel = ch_open('127.0.0.1:' . s:preview_port, {
          \ 'mode': 'raw',
          \ 'timeout': 200,
          \ 'close_cb': {_ -> 0},
          \ })
    call ch_sendraw(channel, request)
    call ch_close_in(channel)
    return 1
  catch
    return 0
  endtry
endfunction

function! weavon#preview_sync(line) abort
  if !get(g:, 'weavon_preview_sync', 1)
    return
  endif
  if !s:preview_running() || s:preview_buffer != bufnr('%')
    return
  endif
  if s:now_ms() < s:preview_suppress_until
    return
  endif
  let s:preview_pending = a:line
  if s:preview_send_timer != -1
    call timer_stop(s:preview_send_timer)
  endif
  let s:preview_send_timer = timer_start(120, {-> s:preview_flush()})
endfunction

function! s:preview_flush() abort
  let s:preview_send_timer = -1
  if !s:preview_running() || s:preview_buffer != bufnr('%')
    return
  endif
  if s:now_ms() < s:preview_suppress_until
    return
  endif
  call weavon#preview_send('/sync', {'line': s:preview_pending})
endfunction

function! weavon#preview_sse_events(buffer) abort
  let events = []
  let rest = substitute(a:buffer, "\r\n", "\n", 'g')
  while 1
    let index = stridx(rest, "\n\n")
    if index < 0
      break
    endif
    let frame = rest[: index - 1]
    let rest = rest[index + 2 :]
    let event = ''
    let data = []
    for raw in split(frame, "\n")
      let line = substitute(raw, '\r$', '', '')
      if line =~# '^event:'
        let event = substitute(line[6:], '^ ', '', '')
      elseif line =~# '^data:'
        call add(data, substitute(line[5:], '^ ', '', ''))
      endif
    endfor
    if event !=# '' || !empty(data)
      call add(events, {'event': event, 'data': join(data, "\n")})
    endif
  endwhile
  return [events, rest]
endfunction

function! s:preview_on_cursor(data) abort
  try
    let message = json_decode(a:data)
  catch
    return
  endtry
  if type(message) != v:t_dict
    return
  endif
  let line = get(message, 'line', 0)
  if type(line) != v:t_number || line <= 0
    return
  endif
  if s:preview_buffer <= 0 || bufnr('%') != s:preview_buffer || !bufloaded(s:preview_buffer)
    return
  endif
  let line = min([line, line('$')])
  let s:preview_suppress_until = s:now_ms() + 400.0
  if get(message, 'jump', 0)
    call cursor(line, 1)
  else
    let view = winsaveview()
    let view.topline = line
    call winrestview(view)
  endif
endfunction

function! s:is_sse(channel) abort
  return type(s:preview_sse) == v:t_channel && a:channel == s:preview_sse
endfunction

function! s:preview_on_sse(channel, message) abort
  if !s:is_sse(a:channel)
    return
  endif
  let s:preview_sse_buffer .= a:message
  if !s:preview_sse_ready
    let index = stridx(s:preview_sse_buffer, "\r\n\r\n")
    if index < 0
      return
    endif
    let s:preview_sse_buffer = s:preview_sse_buffer[index + 4 :]
    let s:preview_sse_ready = 1
  endif
  let [events, rest] = weavon#preview_sse_events(s:preview_sse_buffer)
  let s:preview_sse_buffer = rest
  for event in events
    if event.event ==# 'cursor'
      call s:preview_on_cursor(event.data)
    endif
  endfor
endfunction

function! s:preview_sse_closed(channel) abort
  if s:is_sse(a:channel)
    let s:preview_sse = 0
    call s:preview_schedule_connect()
  endif
endfunction

function! s:preview_schedule_connect() abort
  if s:preview_stopping || !s:preview_running() || !get(g:, 'weavon_preview_sync', 1)
    return
  endif
  if s:preview_connect_timer != -1
    call timer_stop(s:preview_connect_timer)
  endif
  let s:preview_connect_timer = timer_start(200, {-> s:preview_connect_events()})
endfunction

function! s:preview_connect_events() abort
  let s:preview_connect_timer = -1
  if s:preview_stopping || !s:preview_running() || s:preview_port <= 0
        \ || !get(g:, 'weavon_preview_sync', 1)
    return
  endif
  if type(s:preview_sse) == v:t_channel
    return
  endif
  try
    let s:preview_sse = ch_open('127.0.0.1:' . s:preview_port, {
          \ 'mode': 'raw',
          \ 'callback': function('s:preview_on_sse'),
          \ 'close_cb': function('s:preview_sse_closed'),
          \ 'timeout': 500,
          \ })
    let s:preview_sse_buffer = ''
    let s:preview_sse_ready = 0
    call ch_sendraw(s:preview_sse,
          \ "GET /cursor/events HTTP/1.1\r\nHost: 127.0.0.1\r\nAccept: text/event-stream\r\nConnection: keep-alive\r\n\r\n")
  catch
    let s:preview_sse = 0
    call s:preview_schedule_connect()
  endtry
endfunction

function! s:preview_bound(port) abort
  if !s:preview_running()
    return
  endif
  let s:preview_port = a:port
  call s:notify(printf('preview at http://127.0.0.1:%d/', a:port), '')
  call s:preview_connect_events()
  call weavon#preview_sync(line('.'))
endfunction

function! s:on_preview_stderr(token, message) abort
  if a:token != s:preview_token || s:preview_port > 0
    return
  endif
  let lines = split(s:preview_stderr . a:message, "\n", 1)
  let s:preview_stderr = lines[-1]
  for line in lines[:-2]
    let port = str2nr(matchstr(line, ' at http://127\.0\.0\.1:\zs\d\+\ze/\r\=$'))
    if port > 0
      let s:preview_stderr = ''
      return s:preview_bound(port)
    endif
  endfor
endfunction

function! s:preview_close() abort
  if s:preview_send_timer != -1
    call timer_stop(s:preview_send_timer)
    let s:preview_send_timer = -1
  endif
  if s:preview_connect_timer != -1
    call timer_stop(s:preview_connect_timer)
    let s:preview_connect_timer = -1
  endif
  if type(s:preview_sse) == v:t_channel
    let channel = s:preview_sse
    let s:preview_sse = 0
    if ch_status(channel) !=# 'closed'
      call ch_close(channel)
    endif
  endif
  let s:preview_sse_buffer = ''
  let s:preview_sse_ready = 0
  let s:preview_buffer = 0
  let s:preview_port = 0
  let s:preview_stderr = ''
  let s:preview_pending = 0
  let s:preview_suppress_until = 0.0
endfunction

function! s:on_preview_exit(token, result) abort
  if a:token != s:preview_token
    return
  endif
  let s:preview_job = 0
  call s:preview_close()
  if s:preview_stopping
    let s:preview_stopping = 0
    return
  endif
  if a:result.code != 0
    call s:failed(a:result)
  endif
endfunction

function! weavon#preview(buf, format) abort
  let buf = a:buf <= 0 ? bufnr('%') : a:buf
  let file = s:buf_file(buf)
  if file ==# ''
    return s:error('save the buffer before :WeavonPreview.')
  endif
  let format = a:format ==# '' ? 'html' : a:format
  if index(['html', 'pdf', 'slides'], format) < 0
    return s:error(printf('%s is not a preview format. Use html, pdf or slides.', format))
  endif
  if getbufvar(buf, '&modified')
    call s:notify('the buffer has unsaved changes. The preview shows the saved file. Use :WeavonPreview! to write first.', 'WarningMsg')
  endif
  let path = fnamemodify(file, ':p')
  let port = get(g:, 'weavon_preview_port', 0)
  let args = ['preview', path, '--format', format, '--port', string(port)]
  if get(g:, 'weavon_preview_open', 1)
    call add(args, '--open')
  endif
  call extend(args, get(g:, 'weavon_preview_args', []))
  call weavon#preview_stop()
  let s:preview_token += 1
  let s:preview_stopping = 0
  let s:preview_buffer = buf
  let s:preview_job = weavon#run(args, {'cwd': fnamemodify(path, ':h'), 'stdin': v:null,
        \ 'on_stderr': function('s:on_preview_stderr', [s:preview_token])},
        \ function('s:on_preview_exit', [s:preview_token]))
  if type(s:preview_job) != v:t_job
    let s:preview_buffer = 0
  endif
endfunction

function! weavon#preview_stop() abort
  let s:preview_stopping = 1
  call s:preview_close()
  if type(s:preview_job) != v:t_job
    let s:preview_job = 0
    let s:preview_stopping = 0
    return
  endif
  call job_stop(s:preview_job)
  let s:preview_job = 0
endfunction

function! s:preview_wipeout(buf) abort
  if a:buf > 0 && a:buf == s:preview_buffer
    call weavon#preview_stop()
  endif
endfunction

function! weavon#complete_preview(arglead, cmdline, cursorpos) abort
  return filter(['html', 'pdf', 'slides'], 'stridx(v:val, a:arglead) == 0')
endfunction

function! s:on_convert(out, result) abort
  if a:result.code != 0
    return s:failed(a:result)
  endif
  call s:wrote(a:out)
endfunction

function! s:pdf_args_without_engine() abort
  let out = []
  let args = get(g:, 'weavon_pdf_args', [])
  let index = 0
  while index < len(args)
    let arg = args[index]
    if arg ==# '--pdf-engine'
      let index += 2
      continue
    elseif arg =~# '^--pdf-engine='
      let index += 1
      continue
    endif
    call add(out, arg)
    let index += 1
  endwhile
  if len(out) != len(args) && !s:engine_warned
    let s:engine_warned = 1
    call s:notify('g:weavon_pdf_args cannot change --pdf-engine. The plugin uses the embedded engine.', 'WarningMsg')
  endif
  return out
endfunction

function! weavon#convert(to, output) abort
  let ext = get(s:output_extensions, a:to, '')
  if ext ==# ''
    return s:error(printf('%s is not an output format of :WeavonConvert.', a:to))
  endif
  let src = weavon#source(bufnr('%'))
  let out = a:output !=# '' ? fnamemodify(a:output, ':p') : weavon#output_path(src.file, ext, '')
  let args = copy(src.args)
  call extend(args, ['-t', a:to, '-o', out])
  if has_key(s:standalone, a:to)
    call add(args, '-s')
  endif
  if a:to ==# 'pdf'
    call add(args, '--pdf-engine=embedded')
    call extend(args, s:pdf_args_without_engine())
  endif
  call weavon#run(args, src, function('s:on_convert', [out]))
endfunction

function! s:on_diff(out, result) abort
  if a:result.code != 0
    return s:failed(a:result)
  endif
  call s:wrote(a:out)
endfunction

function! weavon#diff(old_file, to, output) abort
  let to = a:to ==# '' ? 'html' : a:to
  let ext = get(s:diff_extensions, to, '')
  if ext ==# ''
    return s:error(printf('%s is not an output format of :WeavonDiff.', to))
  endif
  let src = weavon#source(bufnr('%'))
  let out = a:output !=# '' ? fnamemodify(a:output, ':p') : weavon#output_path(src.file, ext, '.diff')
  let new_args = src.args[0] ==# '-f' ? ['--from-new', src.args[1], '-'] : src.args
  let args = ['diff', fnamemodify(a:old_file, ':p')] + new_args
  call extend(args, ['-t', to, '-o', out])
  if to ==# 'html'
    call add(args, '-s')
  endif
  call weavon#run(args, src, function('s:on_diff', [out]))
endfunction

function! s:command_convert(...) abort
  if a:0 >= 1 && a:1 !=# ''
    return weavon#convert(a:1, a:0 >= 2 ? a:2 : '')
  endif
  let formats = weavon#formats()
  let menu = ['Weavon output format:']
  let index = 1
  for name in formats
    call add(menu, printf('%2d. %s', index, name))
    let index += 1
  endfor
  let choice = inputlist(menu)
  if choice >= 1 && choice <= len(formats)
    call weavon#convert(formats[choice - 1], '')
  endif
endfunction

function! s:command_pdf(...) abort
  call weavon#convert('pdf', a:0 >= 1 ? a:1 : '')
endfunction

function! s:command_lint() abort
  call weavon#lint(0, 1)
endfunction

function! s:command_check() abort
  call weavon#check('injection', 0, 1)
endfunction

function! s:command_build(...) abort
  call weavon#build(a:000)
endfunction

function! s:command_open(args) abort
  call weavon#open(a:args)
endfunction

function! s:command_fmt() abort
  call weavon#fmt(0)
endfunction

function! s:command_diff(...) abort
  if a:0 >= 1
    call weavon#diff(a:1, a:0 >= 2 ? a:2 : '', a:0 >= 3 ? a:3 : '')
  endif
endfunction

function! s:command_preview(bang, ...) abort
  let buf = bufnr('%')
  if a:bang && getbufvar(buf, '&modified')
    if s:buf_file(buf) ==# ''
      return s:error('save the buffer before :WeavonPreview.')
    endif
    silent write
  endif
  call weavon#preview(buf, a:0 >= 1 ? a:1 : '')
endfunction

function! s:command_preview_sync() abort
  let g:weavon_preview_sync = !get(g:, 'weavon_preview_sync', 1)
  call s:notify('preview sync is ' . (g:weavon_preview_sync ? 'on' : 'off'), '')
endfunction

function! weavon#complete_convert(arglead, cmdline, cursorpos) abort
  let words = split(strpart(a:cmdline, 0, a:cursorpos), '\s\+')
  let limit = a:arglead ==# '' ? 1 : 2
  if len(words) > limit
    return getcompletion(a:arglead, 'file')
  endif
  return filter(weavon#formats(), 'stridx(v:val, a:arglead) == 0')
endfunction

function! weavon#complete_open(arglead, cmdline, cursorpos) abort
  if stridx(a:arglead, '#') >= 0
    return []
  endif
  return getcompletion(a:arglead, 'file')
endfunction

function! weavon#create_commands() abort
  command! -nargs=* -complete=customlist,weavon#complete_convert
        \ WeavonConvert call s:command_convert(<f-args>)
  command! -nargs=? -complete=file WeavonPdf call s:command_pdf(<f-args>)
  command! -nargs=0 WeavonLint call s:command_lint()
  command! -nargs=0 WeavonCheck call s:command_check()
  command! -nargs=* -complete=file WeavonBuild call s:command_build(<f-args>)
  command! -nargs=+ -complete=customlist,weavon#complete_open WeavonOpen call s:command_open(<q-args>)
  command! -nargs=0 WeavonFmt call s:command_fmt()
  command! -nargs=+ -complete=file WeavonDiff call s:command_diff(<f-args>)
  command! -nargs=? -bang -complete=customlist,weavon#complete_preview
        \ WeavonPreview call s:command_preview(<bang>0, <f-args>)
  command! -nargs=0 WeavonPreviewStop call weavon#preview_stop()
  command! -nargs=0 WeavonPreviewSync call s:command_preview_sync()
endfunction

function! weavon#create_autocmd() abort
  augroup weavon
    autocmd!
    if get(g:, 'weavon_lint_on_save', 1)
      autocmd BufWritePost *
            \ if has_key(weavon#input_formats(),
            \ getbufvar(str2nr(expand('<abuf>')), '&filetype'))
            \ | call weavon#lint(str2nr(expand('<abuf>')), 0)
            \ | endif
    endif
    autocmd CursorMoved,CursorMovedI * call weavon#preview_sync(line('.'))
    if exists('##WinScrolled')
      autocmd WinScrolled * call weavon#preview_sync(line('w0'))
    endif
    autocmd BufDelete,BufWipeout * call s:preview_wipeout(str2nr(expand('<abuf>')))
    autocmd VimLeavePre * call weavon#preview_stop()
  augroup END
endfunction

function! weavon#setup(opts) abort
  if has_key(a:opts, 'cmd')
    let g:weavon_cmd = a:opts.cmd
  endif
  if has_key(a:opts, 'lint_on_save')
    let g:weavon_lint_on_save = a:opts.lint_on_save
  endif
  if has_key(a:opts, 'pdf_args')
    let g:weavon_pdf_args = a:opts.pdf_args
  endif
  if has_key(a:opts, 'preview_args')
    let g:weavon_preview_args = a:opts.preview_args
  endif
  if has_key(a:opts, 'preview_port')
    let g:weavon_preview_port = a:opts.preview_port
  endif
  if has_key(a:opts, 'preview_open')
    let g:weavon_preview_open = a:opts.preview_open
  endif
  if has_key(a:opts, 'preview_sync')
    let g:weavon_preview_sync = a:opts.preview_sync
  endif
  call weavon#create_commands()
  call weavon#create_autocmd()
endfunction

let &cpo = s:save_cpo
unlet s:save_cpo
