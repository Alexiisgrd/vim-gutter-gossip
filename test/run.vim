" Run the tests from the root of the repository:
"
"   test/run.sh [path/to/vim]
"
" The exit code is 0 when every test passes. They work in a new repository, in
" a temporary folder.

set nocompatible t_Co=256 encoding=utf-8 hidden noswapfile nomore
let s:root = expand('<sfile>:p:h:h')
execute 'set runtimepath^=' . fnameescape(s:root)
set columns=60 lines=24
let g:guttergossip_delay = 20
runtime plugin/guttergossip.vim

let s:results = []
let s:group = exists('*sign_place') ? 'group=* ' : ''
let s:dir = tempname()
call mkdir(s:dir . '/sub', 'p')

function! s:git(args) abort
  let out = system('git -C ' . shellescape(s:dir) . ' -c user.name=test -c user.email=test@example.com '
        \ . '-c commit.gpgsign=false -c core.autocrlf=false ' . a:args)
  if v:shell_error
    throw 'git ' . a:args . ': ' . out
  endif
endfunction

" The signs of the plugin: {line: kind}.
function! s:signs() abort
  let signs = {}
  for line in split(execute('sign place ' . s:group . 'buffer=' . bufnr('%')), "\n")
    let found = matchlist(line, 'line=\(\d\+\).*name=GutterGossip\(\w\+\)')
    if !empty(found)
      let signs[found[1]] = found[2]
    endif
  endfor
  return signs
endfunction

" Wait until the signs are {expected}: git runs in the background.
function! s:expect(expected, name) abort
  let start = reltime()
  while s:signs() != a:expected && reltimefloat(reltime(start)) < 5
    call getchar(1)
    sleep 10m
  endwhile
  call assert_equal(a:expected, s:signs(), a:name)
endfunction

" A file that is committed, with lines 1 to 10.
function! s:file(name) abort
  silent! %bwipeout!
  call writefile(map(range(1, 10), '"line " . v:val'), s:dir . '/' . a:name)
  call s:git('add -A')
  call s:git('commit -q --allow-empty -m test')
  execute 'edit' fnameescape(s:dir . '/' . a:name)
endfunction

" Tell Vim that the text changed: this event needs the main loop.
function! s:changed() abort
  doautocmd <nomodeline> TextChanged
endfunction

function! Test_kinds() abort
  call s:file('kinds.txt')
  call append(3, ['new', 'new'])
  call setline(8, 'other')
  call s:changed()
  call s:expect({'4': 'Added', '5': 'Added', '8': 'Changed'}, 'added, changed')
  call assert_equal([[4, 5], [8, 8]], guttergossip#hunks())
  call assert_equal([2, 1, 0], guttergossip#count())
  call assert_equal('+2 ~1', guttergossip#text())
  silent %delete _
  call setline(1, map(range(1, 10), '"line " . v:val'))
  call s:changed()
  call s:expect({}, 'back')
  silent 5,6delete _
  call s:changed()
  call s:expect({'4': 'Removed'}, 'removed')
  silent 1delete _
  call s:changed()
  call s:expect({'1': 'RemovedAbove', '3': 'Removed'}, 'removed at the top')
  call assert_equal([0, 0, 3], guttergossip#count())
  silent %delete _
  call setline(1, map(range(1, 10), '"line " . v:val'))
  silent 4,5delete _
  call setline(3, 'other')
  call s:changed()
  call s:expect({'3': 'ChangedRemoved'}, 'changed and removed')
  silent %delete _
  call s:changed()
  call s:expect({'1': 'RemovedAbove'}, 'empty')
endfunction

function! Test_base() abort
  call s:file('sub/with space [1].txt')
  call setline(2, 'staged')
  silent write
  call s:expect({'2': 'Changed'}, 'written')
  call s:git('add -A')
  doautocmd <nomodeline> FocusGained
  call s:expect({}, 'staged')
  let g:guttergossip_base = 'head'
  call guttergossip#refresh()
  call s:expect({'2': 'Changed'}, 'last commit')
  call s:git('commit -q -m test')
  doautocmd <nomodeline> FocusGained
  call s:expect({}, 'committed')
  unlet g:guttergossip_base
  call guttergossip#refresh()
endfunction

function! Test_formats() abort
  " DOS lines, no end of line at the end, another encoding: no difference.
  call writefile(["one\r", "two\r", ''], s:dir . '/dos.txt', 'b')
  call writefile(['one', 'two'], s:dir . '/noeol.txt', 'b')
  call writefile(["caf\xe9", 'two', ''], s:dir . '/latin.txt', 'b')
  call writefile([], s:dir . '/empty.txt')
  call s:git('add -A')
  call s:git('commit -q -m test')
  for name in ['dos.txt', 'noeol.txt', 'latin.txt', 'empty.txt']
    execute 'edit' fnameescape(s:dir . '/' . name)
    call setline(2, 'other')
    call s:changed()
    call s:expect(name ==# 'empty.txt' ? {'1': 'Added', '2': 'Added'} : {'2': 'Changed'}, name)
    edit!
    call s:expect({}, name . ' again')
  endfor
endfunction

function! Test_no_git() abort
  " Not tracked, not in a repository, not a file.
  call s:file('known.txt')
  call writefile(['x'], s:dir . '/unknown.txt')
  execute 'edit' fnameescape(s:dir . '/unknown.txt')
  call setline(1, 'y')
  call s:changed()
  sleep 200m
  call s:expect({}, 'not tracked')
  execute 'edit' fnameescape(tempname())
  call setline(1, 'y')
  sleep 200m
  call s:expect({}, 'no repository')
  new
  setlocal buftype=nofile
  call s:changed()
  close
  call assert_match('no change', execute('GutterGossip next'))
endfunction

function! Test_moves() abort
  call s:file('moves.txt')
  call setline(2, 'other')
  call setline(5, '  other')
  silent 9delete _
  call s:changed()
  call s:expect({'2': 'Changed', '5': 'Changed', '8': 'Removed'}, 'three')
  call cursor(1, 1)
  GutterGossip next
  call assert_equal(2, line('.'))
  GutterGossip next
  call assert_equal([5, 3], [line('.'), col('.')])
  GutterGossip next
  call assert_equal(8, line('.'))
  call assert_match('no more', execute('GutterGossip next'))
  nmap gp <Plug>(guttergossip-previous)
  call feedkeys('2gp', 'tx')
  call assert_equal(2, line('.'))
  call assert_match('unknown', execute('GutterGossip what'))
endfunction

function! Test_others() abort
  " The sign of another plugin on the same line is the one that shows.
  call s:file('others.txt')
  sign define Other text=E>
  call setline(2, 'other')
  call s:changed()
  call s:expect({'2': 'Changed'}, 'one')
  execute 'sign place 99 line=2 name=Other buffer=' . bufnr('%')
  doautocmd <nomodeline> User LspkitDiagnostics
  redraw
  call assert_equal('E>', nr2char(screenchar(2, 1)) . nr2char(screenchar(2, 2)))
  " It is not removed with the others.
  GutterGossip
  call assert_equal({}, s:signs())
  call assert_match('name=Other', execute('sign place buffer=' . bufnr('%')))
  GutterGossip
  call s:expect({'2': 'Changed'}, 'back')
endfunction

function! Test_options() abort
  call s:file('options.txt')
  let g:guttergossip_added = '>>'
  let g:guttergossip_changed = "\u2502"
  let g:guttergossip_removed = '|"'
  call guttergossip#refresh()
  call assert_match('text=>>', execute('sign list GutterGossipAdded'))
  call assert_match('text=\~ ', execute('sign list GutterGossipChanged'))
  call assert_match('text=_ ', execute('sign list GutterGossipRemoved'))
  unlet g:guttergossip_added g:guttergossip_changed g:guttergossip_removed
  call append(0, 'new')
  let g:guttergossip_max_lines = 10
  call guttergossip#refresh()
  sleep 200m
  call s:expect({}, 'too long')
  unlet g:guttergossip_max_lines
  call guttergossip#refresh()
  call s:expect({'1': 'Added'}, 'long enough')
  call assert_equal('', guttergossip#part())
  let g:guttergossip_status = 1
  call assert_equal('+1', guttergossip#part())
  unlet g:guttergossip_status
endfunction

function! TestEvent() abort
  let s:events = get(s:, 'events', 0) + 1
endfunction

function! Test_event() abort
  call s:file('event.txt')
  autocmd User GutterGossipChanged call TestEvent()
  call setline(1, 'x')
  call s:changed()
  call s:expect({'1': 'Changed'}, 'event')
  call assert_equal(1, s:events)
  autocmd! User GutterGossipChanged
  " Nothing is written in the repository.
  let before = getftime(s:dir . '/.git/index')
  call guttergossip#refresh()
  call s:expect({'1': 'Changed'}, 'again')
  call assert_equal(before, getftime(s:dir . '/.git/index'))
endfunction

function! Test_tuner() abort
  let help = join(readfile(s:root . '/doc/guttergossip.txt'), "\n")
  for option in g:tuner_registry['vim-gutter-gossip'].options
    call assert_match('\*g:' . option.name . '\*', help)
  endfor
  for scheme in ['desert', 'default']
    execute 'colorscheme' scheme
    call assert_match('links to', execute('highlight GutterGossipAdded'), scheme)
  endfor
endfunction

" The French texts: README.fr.md, the help (same tags as in English), and the
" descriptions of the options shown by vim-tuner.
function! Test_french() abort
  let tags = {}
  for ext in ['txt', 'frx']
    let tags[ext] = []
    let file = glob(s:root . '/doc/*.' . ext)
    for line in readfile(file)
      call assert_true(strdisplaywidth(line) <= 80, file . ': ' . line)
      call assert_notmatch('[^\x01-\x7e]', line, file)
      call substitute(line, '\%(^\|\s\)\*\zs[^* \t|]\+\ze\*\%(\s\|$\)', '\=add(tags[ext], submatch(0))', 'g')
    endfor
  endfor
  call assert_equal(uniq(sort(tags.txt)), uniq(sort(tags.frx)))
  call assert_true(filereadable(s:root . '/README.fr.md'))
  for spec in values(get(g:, 'tuner_registry', {}))
    for item in [spec] + get(spec, 'options', [])
      call assert_true(get(item, 'description_fr', '') !=# '', string(item))
      call assert_notmatch('[^\x01-\x7e]', get(item, 'description_fr', ''))
    endfor
  endfor
endfunction

function! Test_ascii() abort
  for file in split(glob(s:root . '/{plugin,autoload,doc,test}/*.{vim,txt,sh}'), "\n")
        \ + [s:root . '/README.md']
    call assert_equal([], filter(readfile(file), 'v:val =~# "[^\\x01-\\x7e]"'), file)
  endfor
endfunction

function! s:run() abort
  let failed = 0
  " test/run.sh gives a CTRL-D to Vim.
  while getchar(1)
    call getchar(0)
  endwhile
  call s:git('init -q')
  for name in ['Test_kinds', 'Test_base', 'Test_formats', 'Test_no_git', 'Test_moves', 'Test_others',
        \ 'Test_options', 'Test_event', 'Test_tuner', 'Test_french', 'Test_ascii']
    let v:errors = []
    try
      call call(name, [])
    catch
      call add(v:errors, v:exception . ' @ ' . v:throwpoint)
    endtry
    if empty(v:errors)
      call add(s:results, 'ok   ' . name)
    else
      let failed += 1
      call add(s:results, 'FAIL ' . name)
      call extend(s:results, map(copy(v:errors), '"     " . v:val'))
    endif
  endfor
  call add(s:results, printf('%s -- Vim %d.%d', failed ? 'FAILED' : 'PASSED',
        \ v:version / 100, v:version % 100))
  if $GUTTERGOSSIP_TEST_OUT !=# ''
    call writefile(s:results, $GUTTERGOSSIP_TEST_OUT)
  endif
  call delete(s:dir, 'rf')
  if failed
    cquit!
  endif
  qall!
endfunction

autocmd VimEnter * nested call s:run()
