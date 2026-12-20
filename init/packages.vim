"===================================================
" Packages config by W.Chen
" Sourced by: ../init.vim
"===================================================

" Packages ---------------------------------------------------------------{{{1
" vim 内置并自动启用的packages
let s:packages = [ 'netrw', 'vim-markdown-tpope' ]

" 增强%在配对关键字间跳转
packadd! matchit
let s:packages += [ 'matchit' ]

" 短暂地高亮最近的 yank 命令影响的区域
if has('patch-9.1.1230')
    packadd! hlyank
    let s:packages += [ 'hlyank' ]
endif

if has('patch-9.1.0375')
    packadd! comment
    let s:packages += [ 'comment' ]
endif

if has('patch-9.0.0000') && !has('nvim')
    packadd! vim9-stargate
    let s:packages += [ 'vim9-stargate' ]
endif

" if (has('nvim-0.10') || (v:version >= 901))
"     packadd! wiki.vim
"     let s:packages += [ 'wiki.vim' ]
" endif

if has('patch-9.1.1270')
    packadd! vim-markdown-plus
    let s:packages += [ 'vim-markdown-plus' ]
endif

" 统一目录入口：helptoc 原生类型委托内置 helptoc，其余走 fold/缩进
if has('popupwin')
    packadd! vim9-toc
    let s:packages += [ 'vim9-toc' ]
endif

" Markdown 笔记 → PDF 书（DachuBook CLI 的薄封装）
packadd! vim-dachubook
let s:packages += [ 'vim-dachubook' ]

" if has('patch-9.1.0497')
"     packadd! nohlsearch
"     let s:packages += [ 'nohlsearch' ]
" endif

packadd! vim-cool
let s:packages += [ 'vim-cool' ]

" packadd! vimnc
" let s:packages += [ 'vimnc' ]

" Im-select: IME auto switch via im-control (TSF)
if filereadable('c:/Apps/VimReader/lib/utils/im-control/im-control.exe')
  packadd! vim-im-select
  let s:packages += [ 'vim-im-select' ]
endif

if !has('nvim') && v:version >= 802 && has('job') && has('channel')
  packadd! vim-weavon
  let s:packages += [ 'vim-weavon' ]
endif

" source packages config -------------------------------------------------{{{1
if len(get(s:, 'packages', [])) !=# 0
    for pack in s:packages
        let pack_config = g:plugin_config_path . pack . '.vim'
        if filereadable(pack_config)
            execute 'source ' . pack_config
        endif
    endfor
endif
