" https://www.github.com/skywind3000/vim-quickui
" manual: https://github.com/skywind3000/vim-quickui/blob/master/MANUAL.md
" multiple menu namespaces: https://github.com/skywind3000/vim-quickui/wiki/Menu-Namespaces

" clear all the menus ----------------------------------------------------{{{1
call quickui#menu#reset()

" File -------------------------------------------------------------------{{{1
call quickui#menu#install('&File', [
    \ [ "&New File", 'tabnew', '新建文档'],
    \ [ "&Open File ...", 'bro edit', '打开...'],
    \ ["-"],
    \ [ "&Save", 'w', '保存'],
    \ [ "Save All", 'wa', '保存所有文件'],
    \ [ "Save As ...", 'bro w', '另存为...'],
    \ ["-"],
    \ ['Pandoc To &PDF', 'PandocToPDF', '将 markdwon 转为 PDF'],
    \ ['Pandoc To &DOCX', 'PandocToDOCX', '将 markdwon 转为 DOCX'],
    \ ['Pandoc To &HTML', 'PandocToHTML', '将 markdwon 转为 HTML'],
    \ ["-"],
    \ ['DachuBook &Page', 'DachuBookPage', '当前文件 → 单页 PDF'],
    \ ['DachuBook &Tree', 'DachuBookTree', '当前文件作为入口 → 目录树 PDF'],
    \ ["-"],
    \ [ "&Close Window", 'close', '关闭当前窗口'],
    \ [ "Close &Tab", ':tabclose', '关闭当前标签页'],
    \ ["-"],
    \ [ "&Quit", 'quit', '退出当前窗口'],
    \ [ "Save &All and Quit", 'wqa', '保存并退出'],
    \ [ "Quit &Without Saving", 'quit!', '不保存退出'],
    \ ])

" Edit -------------------------------------------------------------------{{{1
call quickui#menu#install("&Edit", [
    \ ['Set Filetype &Markdown', 'set ft=markdown', '将文件类型设置为 Markdown'],
    \ ["-"],
    \ ['&OCRClean', 'OCRClean', '清理 OCR 文档的格式'],
    \ ['&LLMClean', 'LLMClean', '清理 AI Markdown 格式'],
    \ ['gq&Format', 'normal! ggVGgq', '全文 gq 格式化'],
    \ ['&Un gqFormat', 'UngqFormat', '恢复 gq 格式化'],
    \ ["-"],
    \ ['&Explode to Paragraph', 'call Markdown#Explode2P()', '将行转为段落 explode'],
    \ ['Full To Half &Digit', 'FullToHalfDigit', '全角数字转半角'],
    \ ['Tab to Space', 'call ReTab#Tab2Space()', 'Tab to Space'],
    \ ['Space to Tab', 'call ReTab#Space2Tab()', 'Space to Tab'],
    \ ["-"],
    \ ['Toggle &Code Block', 'CodeBlockToggle', '切换代码块标记'],
    \ ["-"],
    \ ['&Translate Word', 'call Translator#Words("n")', '翻译当前词汇'],
    \ ])

" Wiki -------------------------------------------------------------------{{{1
call quickui#menu#install("&Wiki", [
    \ ['Toc', 'Toc', '打开目录'],
    \ ["-"],
    \ ['&Wiki Index', 'WikiIndex', '打开 Wiki Index'],
    \ ['Wiki Index in Tab', 'call Wikivim#OpenWikiIndexTab()', '打开 Wiki Index in Tab'],
    \ ['&Delete wiki page', 'WikiPageDelete', '删除 wiki page'],
    \ ['&Rename wiki page', 'WikiPageRename', '重命名 wiki page'],
    \ ["-"],
    \ ['Journal &Index', 'call Wikivim#OpenWikiPage("journal.md")', '打开 Journal Index'],
    \ ['&Update Journal Index', 'call Wikivim#UpdateJournalIndex()', '更新 Journal Index'],
    \ ['Open &today journal', 'WikiJournal', '打开 today journal'],
    \ ['Open &next journal', 'WikiJournalNext', '打开 next journal'],
    \ ['Open &previous journal', 'WikiJournalPrev', '打开 previous journal'],
    \ ["-"],
    \ ['&View markdown image', 'call Markdown#ViewImage()', '打开markdown图片'],
    \ ['Paste image to markdown', 'call mdip#MarkdownClipboardImage()', '粘贴图片到markdown'],
    \ ["-"],
    \ ['WikiTagReload', 'WikiTagReload', 'Source wiki files and reload tags'],
    \ ['ListWikiTag', 'WikiTagList -output cursor', 'List all tags and the wiki pages'],
    \ ['WikiTag&Search', 'WikiTagSearch', 'List wiki pages that contain the desired tag'],
    \ ['WikiTags', 'WikiTags', 'search for and navigate to a tag'],
    \ ])

" Bullet -----------------------------------------------------------------{{{1
call quickui#menu#install("&List", [
    \ ['Change Symbol To 1.', 'normal gl1', '更改当前列表符号为 1.'],
    \ ['Change Symbol To 1)', 'normal gl2', '更改当前列表符号为 1)'],
    \ ['Change Symbol To A.', 'normal glA', '更改当前列表符号为 A.'],
    \ ['Change Symbol To a)', 'normal gla', '更改当前列表符号为 a)'],
    \ ['Change Symbol To *', 'normal gl*', '更改当前列表符号为 *'],
    \ ['Change Symbol To -', 'normal gl-', '更改当前列表符号为 -'],
    \ ['Change Symbol To +', 'normal gl+', '更改当前列表符号为 +'],
    \ ["-"],
    \ ['Demote List Level -->', 'normal gl>', '降低当前列表级别 -->'],
    \ ['&promote List Level <--', 'normal gl<', '提升当前列表级别 <--'],
    \ ['&Renumber List Items', 'normal glr', '重建当前列表编号 renumber'],
    \ ['Delete List Symbol', 'normal gld', '删除当前列表编号 delete'],
    \ ])

" Todo -------------------------------------------------------------------{{{1
call quickui#menu#install("&Todo", [
    \ ['Toggle &Checkbox [ ] <-> none', 'TodoCheckboxToggle', '切换 [ ] <-> none'],
    \ ['Toggle &Done     [ ] <-> [x]', 'TodoDoneToggle', '切换 [ ] <-> [x]'],
    \ ['Toggle &Suspend  [ ] <-> [-]', 'TodoSuspendToggle', '切换 [ ] <-> [-]'],
    \ ['Maturity &Next   [ ] -> [.] -> [o] -> [O] -> [x]', 'TodoMaturityNext', '增加成熟度'],
    \ ['Maturity &Pre    [x] -> [O] -> [o] -> [.] -> [ ]', 'TodoMaturityPrevious', '降低成熟度'],
    \ ['Add &Time to Todo', 'TodoAddTime', '为 todo 项补充时间戳'],
    \ ])

" Vimrc ------------------------------------------------------------------{{{1
call quickui#menu#install("&Vimrc", [
    \ ["&Update plugins", "PlugUpdate", 'Update plugins'],
    \ ["Upgrade vim-plug", "PlugUpgrade", 'Upgrade vim-plug'],
    \ ["Plugin &Status", "PlugStatus", 'List available plugins'],
    \ ["-"],
    \ ["Update &VIMRC", "call Vimrc#Update()", 'Update VIMRC'],
    \ ["&Edit VIMRC", 'VI', '在新窗口编辑VIMRC'],
    \ ["Edit &Menu", 'VM', '在新窗口编辑菜单'],
    \ ["Edit &Navigator", 'VN', '在新窗口编辑导航'],
    \ ["-"],
    \ ['Random ColorScheme &Favorite', 'call Color#RandomFavoriteScheme()', '随机采用最喜欢的colorscheme'],
    \ ['Random ColorScheme &All', 'call Color#RandomColorScheme()', '随机采用所有的colorscheme'],
    \ ])

" Option -----------------------------------------------------------------{{{1
" script inside %{...} will be evaluated and expanded in the string
call quickui#menu#install("&Option", [
    \ ['Toggle &Tab/Space %{&expandtab? "(Space)":"(Tab)"}', 'set expandtab!', 'Tab 与 Space 切换'],
    \ ['Toggle Spell (%{&spell? "On":"Off"})', 'call Spell#Toggle()', '拼写检查 Toggle'],
    \ ['Toggle &Number (%{&number? "On":"Off"})', 'set number!', '行号 Toggle'],
    \ ['Toggle &Relativenumber (%{&relativenumber? "On":"Off"})', 'set relativenumber!', '相对行号 Toggle'],
    \ ['Toggle Wrap (%{&wrap? "On":"Off"})', 'set wrap!', '自动换行 Toggle'],
    \ ["-"],
    \ ['Toggle Cursor &Line (%{&cursorline? "On":"Off"})', 'set cursorline!', '光标行加亮 Toggle'],
    \ ['Toggle &Fold Column (%{&foldcolumn? "On":"Off"})', 'FoldColumnToggle', '折叠栏 Toggle'],
    \ ['Toggle &Multi Column', 'MultiColumnToggle', '多栏模式 Toggle'],
    \ ["-"],
    \ ['Toggle Whitespace &Stripping (%{g:strip_trailing_enabled? "On":"Off"})', 'ToggleStrip', '清除多余的空白 Toggle'],
    \ ['Toggle vim-auto-&popmenu (%{g:apc_enabled? "On":"Off"})', 'ToggleApc', 'vim-auto-popmenu Toggle'],
    \ ["-"],
    \ ["ColorColumn &CursorPos", 'CColumn', '设置 cursor pos 为对齐线'],
    \ ["ColorColumn Text&width", 'CColumnTextwidth', '设置 Textwidth 为对齐线'],
    \ ["ColorColumn Remove&All", 'CColumnRemoveAll', '取消所有的对齐线'],
    \ ["-"],
    \ ["&Options Help", 'tab help options', '关于 options 的帮助文档'],
    \ ])

" Help -------------------------------------------------------------------{{{1
call quickui#menu#install('Hel&p', [
    \ ["&Help", 'tab help', '帮助文档'],
    \ ["Help help", 'tab help helphelp', '如何使用帮助文档'],
    \ ["&Tutorial", 'tab help tutor', '初学者教程'],
    \ ['&Summary', 'tab help help-summary', '帮助小结'],
    \ ['--',''],
    \ ["&Cheatsheet", 'tab help index', '命令索引'],
    \ ['&Quick Reference', 'tab help quickref', '常用命令总览'],
    \ ['&Function List', 'tab help function-list', '函数列表'],
    \ ['T&ips', 'tab help tips', 'Vim 的各种窍门'],
    \ ['--',''],
    \ ["&Pattern", 'tab help pattern.txt', '正则表达式'],
    \ ["&Registers", 'tab help registers', '寄存器'],
    \ ['&Vim Script', 'tab help eval', 'Vim Script'],
    \ ['--',''],
    \ ["&About", 'version', 'VIM 版本'],
    \ ], 10000)

" Menu Setting -----------------------------------------------------------{{{1
let g:quickui_show_tip = 1
let g:quickui_border_style = 2
" availabe color scheme：borland、gruvbox、solarized、papercol dark、papercol light
let g:quickui_color_scheme = 'borland'

" open menu
" The default menus is located in the system namespace.
nnoremap <Leader><Leader>m :call quickui#menu#open()<cr>
