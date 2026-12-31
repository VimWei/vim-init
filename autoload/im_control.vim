" im_control.vim - im-control (Windows TSF) backend for vim-im-select
"
" The plugin is configured in plugin-config/vim-im-select.vim (load-time
" variables and autocmds). This file only provides the
" command builder, the `im-control -g` output parser and a small async
" wrapper used for the Enter/Focus/VimLeave events the plugin does not cover
" the way we want. We only ever switch to English; Chinese is never restored.

" im-control output and job status are irrelevant to us, but Vim and Neovim
" need callbacks attached when job output is captured.
function! s:noop(...) abort
endfunction

function! s:run(cmd) abort
    if has('nvim')
        if exists('*jobstart')
            call jobstart(a:cmd, {
                  \ 'on_stdout': function('s:noop'),
                  \ 'on_stderr': function('s:noop'),
                  \ 'on_exit': function('s:noop'),
                  \ })
        endif
    elseif has('job') && has('channel')
        call job_start(a:cmd, {
              \ 'out_cb': function('s:noop'),
              \ 'err_cb': function('s:noop'),
              \ 'exit_cb': function('s:noop'),
              \ })
    endif
endfunction

" Parse `im-control -g` output ("open native", "open alphanumeric", "close").
" Unknown or empty output yields 'unknown' (never equal to
" g:im_select_default) so the plugin still forces English instead of skipping
" the switch.
function! im_control#parse_im_get(code, stdout, stderr) abort
    let output = tolower(trim(a:stdout))
    if output ==# 'open native' || output ==# 'native'
        return 'native'
    elseif output ==# 'open alphanumeric' || output ==# 'alphanumeric'
        return 'alphanumeric'
    elseif output ==# 'close'
        return 'close'
    endif
    return 'unknown'
endfunction

" g:ImSelectSetImCmd: only 'native' selects Chinese, everything else English.
function! im_control#set_cmd(key) abort
    let mode = a:key ==# 'native' ? 'native' : 'alphanumeric'
    return [g:im_control_command, '-c', mode]
endfunction

" Asynchronously force English (used on Insert/CmdLine/Term Enter,
" FocusGained in normal mode and VimLeavePre).
function! im_control#set_english() abort
    if empty(get(g:, 'im_control_command', ''))
        return
    endif
    call s:run([g:im_control_command, '-c', 'alphanumeric'])
endfunction

function! im_control#on_focus_gained() abort
    if match(mode(), '^\(c\|i\|R\|s\|S\|t\|CTRL\-S\)') < 0
        call im_control#set_english()
    endif
endfunction

function! im_control#on_vim_leave_pre() abort
    " Skip silent Ex mode (e.g. headless tests) so they never touch the IM.
    if mode(1) =~# '^c[ev]'
        return
    endif
    call im_control#set_english()
endfunction

" vim-im-select's s:im_select_enable() registers FocusGained/FocusLost and
" VimLeavePre in the im_select group when plugin/im_select.vim is sourced.
" Focus events are disabled via g:im_select_enable_focus_events = 0; the
" VimLeavePre handler would restore g:im_select_prev_im (possibly 'native')
" through a synchronous shell and is replaced by our own augroup.
function! im_control#strip_upstream_leave() abort
    for event in ['FocusGained', 'FocusLost', 'VimLeavePre']
        if exists('#im_select#' . event)
            execute 'autocmd! im_select ' . event
        endif
    endfor
endfunction

" vim: ts=8 sts=4 sw=4 et
