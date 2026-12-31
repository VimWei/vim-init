" im-select with im-control backend (TSF)
"
" vim-im-select reads these load-time variables when plugin/im_select.vim is
" sourced (after vimrc), so setting them here is early enough.
let g:im_control_command = get(g:, 'im_control_command', 'c:/Apps/VimReader/lib/utils/im-control/im-control.exe')
let g:im_select_enable_for_gvim = 1
let g:im_select_enable_focus_events = 0
let g:im_select_enable_cmd_line = 1
let g:im_select_default = 'alphanumeric'
let g:im_select_keep_default_im = 1
let g:im_select_get_im_cmd = [g:im_control_command, '-g']
let g:ImSelectGetImCallback = function('im_control#parse_im_get')
let g:ImSelectSetImCmd = function('im_control#set_cmd')

" iminsert=2: :lmap is off and IM is on in Insert mode (Vim's own IME handling);
" the actual open/close and native/alphanumeric conversion state is driven by
" im-control.exe via TSF.
set iminsert=2

" The plugin only switches on leaving Insert/CmdLine/Term; we additionally
" force English on entering those modes, FocusGained in normal mode and on
" exit. FocusLost stays disabled and g:im_select_prev_im is never restored.
augroup im_control
    autocmd!
    autocmd InsertEnter,CmdLineEnter * call im_control#set_english()
    if exists('##TermEnter')
        autocmd TermEnter * call im_control#set_english()
    endif
    if exists('##FocusGained')
        autocmd FocusGained * call im_control#on_focus_gained()
    endif
    autocmd VimLeavePre * call im_control#on_vim_leave_pre()
    " plugin/im_select.vim is sourced after vimrc, so strip its VimLeavePre
    " handler once its source finished (VimEnter fallback for older Vim).
    if exists('##SourcePost')
        autocmd SourcePost */plugin/im_select.vim call im_control#strip_upstream_leave()
    elseif exists('##VimEnter')
        autocmd VimEnter * call im_control#strip_upstream_leave()
    endif
augroup END

call im_control#strip_upstream_leave()
