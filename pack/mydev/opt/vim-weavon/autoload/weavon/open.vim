let s:save_cpo = &cpo
set cpo&vim

let s:binary_extensions = {'pdf': 1, 'docx': 1, 'pptx': 1, 'xlsx': 1, 'odt': 1, 'ods': 1, 'epub': 1}

function! s:error(message) abort
  echohl ErrorMsg
  echomsg 'Weavon: ' . a:message
  echohl None
endfunction

function! s:failed(result) abort
  let text = trim(a:result.stderr !=# '' ? a:result.stderr : a:result.stdout)
  if text ==# ''
    let text = printf('weavon stopped with exit code %d.', a:result.code)
  endif
  call s:error(text)
endfunction

function! s:mcp_error(text) abort
  try
    let report = json_decode(a:text)
    if type(report) == v:t_dict && type(get(report, 'diagnostics', v:null)) == v:t_list && !empty(report.diagnostics)
      let first = report.diagnostics[0]
      if type(first) == v:t_dict && has_key(first, 'code') && has_key(first, 'message')
        return printf('%s: %s', first.code, first.message)
      endif
    endif
  catch
  endtry
  return a:text
endfunction

function! s:show_file(file, location) abort
  if has_key(s:binary_extensions, weavon#locator#extension(a:file))
    return weavon#open_external(a:file)
  endif
  try
    execute 'edit ' . fnameescape(a:file)
  catch
    return s:error(v:exception)
  endtry
  if type(a:location) == v:t_dict && has_key(a:location, 'start_line')
    let line = get(a:location, 'start_line', 1)
    let start_col = get(a:location, 'start_col', 1)
    let line = type(line) == v:t_number && line > 0 ? line : 1
    let start_col = type(start_col) == v:t_number && start_col > 0 ? start_col : 1
    let byte_col = byteidxcomp(getline(line), start_col - 1)
    call cursor(line, max([0, byte_col]) + 1)
  elseif type(a:location) == v:t_dict && has_key(a:location, '_top')
    call cursor(1, 1)
  endif
endfunction

function! s:on_inspect(on_result, result) abort
  if a:result.code != 0
    return s:failed(a:result)
  endif
  let reply = {}
  for line in split(a:result.stdout, "\n")
    if trim(line) ==# ''
      continue
    endif
    try
      let message = json_decode(line)
      if type(message) == v:t_dict && get(message, 'id', 0) == 2
        let reply = message
      endif
    catch
    endtry
  endfor
  if has_key(reply, 'error') && type(reply.error) == v:t_dict
    return s:error(get(reply.error, 'message', 'weavon mcp failed.'))
  endif
  let answer = get(reply, 'result', {})
  if type(answer) != v:t_dict || empty(answer) || get(answer, 'isError', 0)
    let content = type(answer) == v:t_dict ? get(answer, 'content', []) : []
    let first = type(content) == v:t_list && !empty(content) ? content[0] : {}
    let text = type(first) == v:t_dict ? get(first, 'text', '') : ''
    return s:error(text !=# '' ? s:mcp_error(text) : 'weavon mcp gave no revision.')
  endif
  let structured = get(answer, 'structuredContent', {})
  call call(a:on_result, [type(structured) == v:t_dict ? structured : {}])
endfunction

function! s:inspect_file(file, on_result) abort
  let root = fnamemodify(a:file, ':h')
  let requests = [
        \ {'jsonrpc': '2.0', 'id': 1, 'method': 'initialize', 'params': {
        \   'protocolVersion': '2025-06-18', 'capabilities': {},
        \   'clientInfo': {'name': 'vim-weavon', 'version': '1'},
        \ }},
        \ {'jsonrpc': '2.0', 'method': 'notifications/initialized'},
        \ {'jsonrpc': '2.0', 'id': 2, 'method': 'tools/call', 'params': {
        \   'name': 'inspect', 'arguments': {'path': fnamemodify(a:file, ':t')},
        \ }},
        \ ]
  let lines = map(requests, {_, req -> json_encode(req)})
  call weavon#run(['mcp', '--root', root], {'cwd': root, 'stdin': join(lines, "\n") . "\n"},
        \ function('s:on_inspect', [a:on_result]))
endfunction

function! s:on_open_inspected(file, address, navigate, inspected) abort
  let current = get(a:inspected, 'revision', {})
  let current_sha = type(current) == v:t_dict ? get(current, 'source_sha256', '') : ''
  if a:address.sha256 !=# ''
    if current_sha ==# ''
      return s:error('weavon mcp gave no revision.')
    endif
    if current_sha !=# a:address.sha256
      return s:error(printf(
            \ 'E_ADDRESS_STALE: %s changed after the address was made. The address is for SHA-256 %s, and the file has %s.',
            \ fnamemodify(a:file, ':t'), a:address.sha256, current_sha))
    endif
  endif
  if a:navigate
    let suffix = '#' . a:address.part.text
    let suffix_len = strlen(suffix)
    for key in ['parts', 'outline']
      let items = get(a:inspected, key, [])
      if type(items) != v:t_list
        continue
      endif
      for item in items
        if type(item) != v:t_dict || !has_key(item, 'location') || type(item.location) != v:t_dict
          continue
        endif
        let addr = get(item, 'address', '')
        if type(addr) == type('') && strlen(addr) >= suffix_len && addr[strlen(addr) - suffix_len :] ==# suffix
          return s:show_file(a:file, item.location)
        endif
      endfor
    endfor
    return s:show_file(a:file, {'_top': 1})
  endif
  call s:show_file(a:file, {})
endfunction

function! weavon#open#addressed(text) abort
  try
    let address = weavon#locator#parse(a:text)
  catch
    return s:error(v:exception)
  endtry
  let file = fnamemodify(address.path, ':p')
  if isdirectory(file) || !filereadable(file)
    return s:error(printf('Weavon cannot find %s.', file))
  endif
  let navigate = !empty(address.part) && !has_key(s:binary_extensions, weavon#locator#extension(file))
  if address.sha256 ==# '' && !navigate
    return s:show_file(file, {})
  endif
  call s:inspect_file(file, function('s:on_open_inspected', [file, address, navigate]))
endfunction

let &cpo = s:save_cpo
unlet s:save_cpo
