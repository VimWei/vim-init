let s:save_cpo = &cpo
set cpo&vim

let s:families = {'pdf': 'fixed', 'pptx': 'fixed', 'xlsx': 'spreadsheet', 'ods': 'spreadsheet'}
let s:no_pages = {
      \ 'flow': 'This format has no fixed pages. Use `bM` or `hNUMBER`.',
      \ 'spreadsheet': 'A spreadsheet has no fixed pages. Use `SHEET/CELL:CELL`.',
      \ }
let s:no_cells = 'A cell range is valid only on a spreadsheet.'
let s:refusals = {
      \ 'page': s:no_pages,
      \ 'page_block': s:no_pages,
      \ 'block': {
      \   'fixed': 'This format has fixed pages. Use `pN/bM`.',
      \   'spreadsheet': 'A spreadsheet has no `bM`. Use `SHEET/CELL:CELL`.',
      \ },
      \ 'heading': {'spreadsheet': 'A spreadsheet has no headings. Use `SHEET/CELL:CELL`.'},
      \ 'range': {'fixed': s:no_cells, 'flow': s:no_cells},
      \ }
let s:unknown_form = 'Not a valid part. Use `pN`, `pN/bM`, `bM`, `hNUMBER`, `SHEET/CELL` or `SHEET/CELL:CELL`.'
let s:max_column = 16384
let s:max_row = 1048576

function! s:number(text, zero) abort
  if a:text !~# '^[0-9]\+$'
    if a:text =~# '[^\x01-\x7f]'
      throw 'A number has ASCII digits only.'
    endif
    throw s:unknown_form
  endif
  if a:text[0] ==# '0'
    throw a:text ==# '0' ? a:zero : 'A number has no leading zero.'
  endif
  if strlen(a:text) > 10 || (strlen(a:text) == 10 && a:text ># '4294967295')
    throw 'A number is at most 4294967295.'
  endif
  return a:text
endfunction

function! s:decode_name(text) abort
  return substitute(a:text, '%2\([35]\)', '\=submatch(1) ==# "3" ? "#" : "%"', 'g')
endfunction

function! s:encode_name(text) abort
  return substitute(substitute(a:text, '%', '%25', 'g'), '#', '%23', 'g')
endfunction

function! s:pdf_page(rest) abort
  if stridx(a:rest, '/') >= 0
    throw '`page=N` does not take `/bM`.'
  endif
  let parts = split(a:rest, '&', 1)
  for parameter in parts[1:]
    if parameter !~# '^[%0-9A-Za-z=,.-]\+$'
      throw 'Not a valid part. A parameter after `&` has letters, digits and `%=,.-` only.'
    endif
  endfor
  let page = s:number(parts[0], 'Page numbers count from 1.')
  return {'kind': 'page', 'text': 'p' . page}
endfunction

function! s:heading(clause) abort
  if a:clause !~# '^[0-9.]\+$'
    throw 'Not a valid part. A clause number has digits and dots only.'
  endif
  if a:clause =~# '\.$'
    throw 'A clause number does not end with a dot.'
  endif
  let parts = split(a:clause, '\.', 1)
  for part in parts
    if part ==# ''
      throw 'A clause number has a number before and after each dot.'
    endif
    call s:number(part, 'Each part of a clause number starts at 1.')
  endfor
  return {'kind': 'heading', 'text': 'h' . a:clause}
endfunction

function! s:cell(text) abort
  if stridx(a:text, '$') >= 0
    throw 'A cell has no `$`.'
  endif
  let match = matchlist(a:text, '^\([A-Za-z]\+\)\([0-9]\+\)$')
  if empty(match)
    throw 'A cell has a column and a row, for example `B4`.'
  endif
  let letters = match[1]
  let digits = match[2]
  if letters !=# toupper(letters)
    throw 'Column letters are upper case.'
  endif
  let column = 0
  let i = 0
  while i < strlen(letters)
    let column = column * 26 + char2nr(letters[i]) - 64
    let i += 1
  endwhile
  if strlen(letters) > 3 || column > s:max_column
    throw 'The last column is `XFD`.'
  endif
  call s:number(digits, 'Row numbers count from 1.')
  let row = str2nr(digits)
  if row > s:max_row
    throw 'The last row is 1048576.'
  endif
  return {'column': column, 'row': row, 'text': letters . digits}
endfunction

function! s:range(part) abort
  let slash = stridx(a:part, '/')
  let sheet = s:decode_name(slash == 0 ? '' : a:part[: slash - 1])
  if sheet ==# ''
    throw 'A sheet name has at least one character.'
  endif
  let refused = matchstr(sheet, '[\\?*[\]:]')
  if refused !=# ''
    throw printf('A sheet name holds no `%s`.', refused)
  endif
  let cells = a:part[slash + 1 :]
  let ends = split(cells, ':', 1)
  if len(ends) == 1
    call add(ends, ends[0])
  endif
  if len(ends) != 2
    throw 'A cell has a column and a row, for example `B4`.'
  endif
  let from = s:cell(ends[0])
  let to = s:cell(ends[1])
  if from.column > to.column || from.row > to.row
    throw 'The first cell is the top-left cell.'
  endif
  return {'kind': 'range', 'text': printf('%s/%s:%s', s:encode_name(sheet), from.text, to.text)}
endfunction

function! s:parse_part(part) abort
  if a:part ==# ''
    throw 'Not a valid part. The part is empty.'
  endif
  if a:part[:4] ==# 'page='
    return s:pdf_page(a:part[5:])
  endif
  if stridx(a:part, '/') >= 0
    let match = matchlist(a:part, '^p\([^/:]*\)/b\([^/:]*\)$')
    if empty(match)
      return s:range(a:part)
    endif
    let page = s:number(match[1], 'Page numbers count from 1.')
    let block = s:number(match[2], 'Block numbers count from 1.')
    return {'kind': 'page_block', 'text': printf('p%s/b%s', page, block)}
  endif
  let form = a:part[0]
  let rest = a:part[1:]
  if form ==# 'p'
    return {'kind': 'page', 'text': 'p' . s:number(rest, 'Page numbers count from 1.')}
  endif
  if form ==# 'b'
    return {'kind': 'block', 'text': 'b' . s:number(rest, 'Block numbers count from 1.')}
  endif
  if form ==# 'h'
    return s:heading(rest)
  endif
  if a:part =~# '^[PBH][0-9]'
    throw 'Not a valid part. The forms `pN`, `bM` and `hNUMBER` use lower case.'
  endif
  if stridx(a:part, '!') >= 0
    throw 'Not a valid part. A range uses `/`, not `!`.'
  endif
  throw s:unknown_form
endfunction

function! weavon#locator#extension(path) abort
  let base = substitute(a:path, '^.*/', '', '')
  let match = matchlist(base, '^.\+\.\([^.]\+\)$')
  return empty(match) ? '' : tolower(match[1])
endfunction

function! weavon#locator#parse(text) abort
  let trimmed = substitute(substitute(a:text, '^ \+', '', ''), ' \+$', '', '')
  let bound = matchlist(trimmed, '^\(\_.\{-}[^ ]\) \+\([0-9a-fA-F]\{64\}\)$')
  let locator = empty(bound) ? trimmed : bound[1]
  let sha256 = empty(bound) ? '' : tolower(bound[2])
  if stridx(locator, '#') < 0
    return {'path': locator, 'part': {}, 'sha256': sha256}
  endif
  if locator =~# '[\x01-\x1f\x7f]'
    throw 'A locator holds no control character.'
  endif
  let pieces = split(locator, '#', 1)
  if len(pieces) > 2
    throw 'A locator holds exactly one `#`. Write `#` in a name as `%23`.'
  endif
  if pieces[0] ==# ''
    throw 'A locator has a path before the `#`.'
  endif
  let path = s:decode_name(pieces[0])
  let part = s:parse_part(pieces[1])
  let ext = weavon#locator#extension(path)
  let family = get(s:families, ext, ext !=# '' ? 'flow' : '')
  let refusal = get(s:refusals[part.kind], family, '')
  if refusal !=# ''
    throw refusal
  endif
  return {'path': path, 'part': part, 'sha256': sha256}
endfunction

let &cpo = s:save_cpo
unlet s:save_cpo
