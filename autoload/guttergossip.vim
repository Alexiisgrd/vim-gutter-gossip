" autoload/guttergossip.vim - compare the buffers with Git, place the signs
"
" For each buffer, in the background:
"   s:fetch()  "git show" writes the file, as Git knows it, in st.base
"   s:diff()   "git diff --no-index" compares it with the lines of the buffer
"   s:place()  the signs
" Nothing is written in the repository.

let s:save_cpo = &cpo
set cpo&vim

let s:on = 0
" buffer number -> state, see s:state()
let s:states = {}
let s:jobs = {}
" The ids of the signs, for a Vim without groups of signs.
let s:first_id = 7601000
let s:next_id = s:first_id
let s:groups = exists('*sign_place') && exists('*sign_unplace')
let s:kinds = ['Added', 'Changed', 'Removed', 'RemovedAbove', 'ChangedRemoved']

function! s:opt(name, default) abort
  let value = get(g:, 'guttergossip_' . a:name, a:default)
  return type(value) == type(a:default) ? value : a:default
endfunction

function! s:warn(text) abort
  echohl WarningMsg
  echo 'GutterGossip: ' . a:text
  echohl None
endfunction

" ------------------------------------------------------------------- signs

" The first of these groups that has a color for the text: many color schemes
" only give a background to DiffAdd.
function! s:link(name, groups) abort
  for group in a:groups
    let id = synIDtrans(hlID(group))
    if synIDattr(id, 'fg', 'cterm') =~# '\d' || synIDattr(id, 'fg#', 'gui') =~# '#'
      break
    endif
  endfor
  execute 'highlight default link GutterGossip' . a:name . ' ' . group
endfunction

function! s:highlights() abort
  call s:link('Added', ['diffAdded', 'Added', 'DiffAdd'])
  call s:link('Changed', ['diffChanged', 'Changed', 'DiffChange'])
  call s:link('Removed', ['diffRemoved', 'Removed', 'DiffDelete'])
endfunction

" A text for a sign: 1 or 2 cells, the default when it is not valid.
function! s:text(name, default) abort
  let text = s:opt(a:name, a:default)
  return text =~# '^[\x21-\x7e]\{1,2}$' && text !~# '[|"\\]' ? text : a:default
endfunction

function! s:define() abort
  let changed = s:text('changed', '~')
  let removed = s:text('removed', '_')
  for [kind, text, group] in [['Added', s:text('added', '+'), 'Added'], ['Changed', changed, 'Changed'],
        \ ['Removed', removed, 'Removed'], ['RemovedAbove', '^', 'Removed'],
        \ ['ChangedRemoved', strpart(changed, 0, 1) . strpart(removed, 0, 1), 'Changed']]
    execute 'sign define GutterGossip' . kind . ' text=' . text
          \ . ' texthl=GutterGossip' . group
  endfor
endfunction

function! s:unplace(buffer) abort
  let st = get(s:states, a:buffer, {})
  if empty(st) || !bufexists(a:buffer)
    return
  endif
  if s:groups
    call sign_unplace('guttergossip', {'buffer': a:buffer})
  else
    for id in st.ids
      execute 'silent! sign unplace ' . id . ' buffer=' . a:buffer
    endfor
  endif
  let st.ids = []
endfunction

" One sign for each line. The signs of the other plugins, such as the errors of
" vim-lspkit, go before these: with a lower priority, or placed after them in a
" Vim that shows the oldest one.
function! s:place(buffer) abort
  let st = s:states[a:buffer]
  call s:unplace(a:buffer)
  if !bufloaded(a:buffer)
    return
  endif
  let total = s:groups ? 0 : len(getbufline(a:buffer, 1, '$'))
  for [line, kind] in st.signs
    let id = s:next_id
    let s:next_id += 1
    if s:groups
      call sign_place(id, 'guttergossip', 'GutterGossip' . kind, a:buffer, {'lnum': line, 'priority': 5})
    elseif line <= total
      execute 'sign place ' . id . ' line=' . line . ' name=GutterGossip' . kind . ' buffer=' . a:buffer
    endif
    call add(st.ids, id)
  endfor
endfunction

" ------------------------------------------------------------------- states

function! s:state(buffer) abort
  if !has_key(s:states, a:buffer)
    " base: file with the text of Git, '' when Git does not know the file.
    " busy: git runs; again: what to do after it, 'fetch' or 'diff'.
    " signs: [line, kind]; hunks: [first line, last line]; tick: b:changedtick
    " of the text that has these signs.
    let s:states[a:buffer] = {'base': '', 'temp': tempname(), 'busy': 0, 'again': '', 'timer': -1,
          \ 'ids': [], 'signs': [], 'hunks': [], 'count': [0, 0, 0], 'tick': -1, 'time': reltime()}
  endif
  return s:states[a:buffer]
endfunction

function! s:forget(buffer) abort
  if has_key(s:states, a:buffer)
    let st = s:states[a:buffer]
    call s:unplace(a:buffer)
    call timer_stop(st.timer)
    for end in ['.base', '.now', '.diff']
      call delete(st.temp . end)
    endfor
    call remove(s:states, a:buffer)
  endif
endfunction

" The path of the file of a buffer, '' when there is nothing to compare.
function! s:path(buffer) abort
  let name = bufname(a:buffer)
  if !s:on || name ==# '' || !bufloaded(a:buffer) || getbufvar(a:buffer, '&buftype') !=# ''
        \ || name =~# '^\a\a\+://'
    return ''
  endif
  " Git knows the target of a link, not the link.
  let path = resolve(fnamemodify(name, ':p'))
  return isdirectory(fnamemodify(path, ':h')) && !isdirectory(path) ? path : ''
endfunction

" -------------------------------------------------------------------- jobs

" Run git, then call {done}(buffer, exit code). Its output goes to {file}.
" Nobody reads its errors, but Vim is told at once when that pipe closes.
function! s:run(buffer, args, file, done) abort
  let options = {'in_io': 'null', 'out_io': 'file', 'out_name': a:file, 'err_io': 'pipe',
        \ 'close_cb': function('s:closed', [a:buffer, function(a:done)])}
  let s:states[a:buffer].busy = 1
  let s:jobs[a:buffer] = job_start(['git'] + a:args, options)
  if job_status(s:jobs[a:buffer]) ==# 'fail'
    let s:states[a:buffer].busy = 0
  endif
endfunction

function! s:closed(buffer, done, channel) abort
  if !has_key(s:states, a:buffer) || !has_key(s:jobs, a:buffer)
    return
  endif
  let job = s:jobs[a:buffer]
  for i in range(50)
    if job_status(job) !=# 'run'
      break
    endif
    sleep 2m
  endfor
  let st = s:states[a:buffer]
  let st.busy = 0
  let again = st.again
  let st.again = ''
  if again ==# 'fetch'
    call s:fetch(a:buffer)
  else
    call a:done(a:buffer, job_info(job).exitval)
    if again ==# 'diff' && has_key(s:states, a:buffer) && !st.busy
      call s:diff(a:buffer)
    endif
  endif
endfunction

" Get the text of Git, then compare.
function! s:fetch(buffer) abort
  let path = s:path(a:buffer)
  if path ==# ''
    return s:forget(a:buffer)
  endif
  let st = s:state(a:buffer)
  if st.busy
    let st.again = 'fetch'
    return
  endif
  let st.time = reltime()
  let base = s:opt('base', 'index') ==# 'head' ? 'HEAD:./' : ':./'
  call s:run(a:buffer, ['-C', fnamemodify(path, ':h'), 'show', '--no-color', '--no-ext-diff', '--no-textconv',
        \ base . fnamemodify(path, ':t')], st.temp . '.base', 's:fetched')
endfunction

function! s:fetched(buffer, code) abort
  let st = s:states[a:buffer]
  let st.base = a:code == 0 ? st.temp . '.base' : ''
  if st.base ==# ''
    " Not in a repository, not tracked, or a conflict.
    return s:show(a:buffer, [])
  endif
  " The same lines as in the buffer: no CR for a DOS file, and always an end
  " of line at the end of the file.
  let lines = readfile(st.base, 'b')
  let last = empty(lines) ? '' : remove(lines, -1)
  if last !=# ''
    call add(lines, last)
  endif
  if getbufvar(a:buffer, '&fileformat') ==# 'dos'
    call map(lines, 'substitute(v:val, "\\r$", "", "")')
  endif
  if getbufvar(a:buffer, '&bomb') && !empty(lines)
    let lines[0] = substitute(lines[0], '^\%xef\%xbb\%xbf', '', '')
  endif
  call writefile(lines, st.base)
  call s:diff(a:buffer)
endfunction

" Compare the buffer with the text of Git.
function! s:diff(buffer) abort
  let st = get(s:states, a:buffer, {})
  if empty(st) || s:path(a:buffer) ==# ''
    return s:forget(a:buffer)
  elseif st.busy
    let st.again = st.again ==# 'fetch' ? 'fetch' : 'diff'
    return
  elseif st.base ==# ''
    return
  endif
  let lines = getbufline(a:buffer, 1, '$')
  let limit = s:opt('max_lines', 20000)
  if limit > 0 && len(lines) > limit
    return s:show(a:buffer, [])
  endif
  if lines ==# ['']
    let lines = []
  endif
  let encoding = getbufvar(a:buffer, '&fileencoding')
  if encoding !=# '' && encoding !=# &encoding && encoding !~# '^\%(utf-\=\%(16\|32\)\|ucs\)'
    call map(lines, 'iconv(v:val, &encoding, encoding)')
  endif
  call writefile(lines, st.temp . '.now')
  let st.asked = getbufvar(a:buffer, 'changedtick')
  call s:run(a:buffer, ['diff', '--no-index', '--no-color', '--no-ext-diff', '--no-textconv', '-U0', '--',
        \ st.base, st.temp . '.now'], st.temp . '.diff', 's:diffed')
endfunction

" git diff ends with 1 when there are differences.
function! s:diffed(buffer, code) abort
  let st = s:states[a:buffer]
  if getbufvar(a:buffer, 'changedtick') != st.asked
    " The text changed in the meantime: these line numbers are wrong.
    return s:later(a:buffer)
  endif
  let hunks = []
  for line in a:code == 1 ? readfile(st.temp . '.diff') : []
    if line =~# '^@@ '
      let found = matchlist(line, '^@@ -\d\+\%(,\(\d\+\)\)\= +\(\d\+\)\%(,\(\d\+\)\)\= @@')
      if !empty(found)
        call add(hunks, [found[1] ==# '' ? 1 : str2nr(found[1]), str2nr(found[2]),
              \ found[3] ==# '' ? 1 : str2nr(found[3])])
      endif
    endif
  endfor
  call s:show(a:buffer, hunks)
endfunction

" Turn the differences, [lines before, first line, lines now], into signs.
function! s:show(buffer, hunks) abort
  let st = s:states[a:buffer]
  let signs = []
  let ranges = []
  let sum = [0, 0, 0]
  for [before, first, now] in a:hunks
    let changed = min([before, now])
    let sum[0] += now - changed
    let sum[1] += changed
    let sum[2] += before - changed
    if now == 0
      call add(signs, [max([first, 1]), first == 0 ? 'RemovedAbove' : 'Removed'])
      call add(ranges, [max([first, 1]), max([first, 1])])
    else
      for i in range(now)
        call add(signs, [first + i, i >= changed ? 'Added'
              \ : i == now - 1 && before > now ? 'ChangedRemoved' : 'Changed'])
      endfor
      call add(ranges, [first, first + now - 1])
    endif
  endfor
  " Lines removed just above a line that has a sign: one sign for each line.
  let seen = {}
  call filter(signs, '!has_key(seen, v:val[0]) && len(extend(seen, {v:val[0]: 1}))')
  let tick = getbufvar(a:buffer, 'changedtick')
  let same = signs ==# st.signs
  if !same || tick != st.tick
    let [st.signs, st.hunks, st.count, st.tick] = [signs, ranges, sum, tick]
    call s:place(a:buffer)
  endif
  if !same
    if s:opt('status', 0) && get(g:, 'loaded_statusquo', 0)
      call statusquo#redraw()
    endif
    if exists('#User#GutterGossipChanged')
      doautocmd <nomodeline> User GutterGossipChanged
    endif
  endif
endfunction

" ------------------------------------------------------------------ events

" Compare after a while without changes.
function! s:later(buffer) abort
  let st = get(s:states, a:buffer, {})
  if !empty(st) && st.base !=# ''
    call timer_stop(st.timer)
    let st.timer = timer_start(max([0, s:opt('delay', 300)]), function('s:timeout', [a:buffer]))
  endif
endfunction

function! s:timeout(buffer, timer) abort
  if has_key(s:states, a:buffer)
    call s:diff(a:buffer)
  endif
endfunction

" git add or git commit in another terminal: look again when the user rests,
" not more than every 5 seconds.
function! s:rest(buffer) abort
  if has_key(s:states, a:buffer) && reltimefloat(reltime(s:states[a:buffer].time)) > 5
    call s:fetch(a:buffer)
  endif
endfunction

" The text was read again: the signs are gone.
function! s:read(buffer) abort
  if has_key(s:states, a:buffer)
    let s:states[a:buffer].tick = -1
  endif
  call s:fetch(a:buffer)
endfunction

" Another plugin placed its signs: put these ones after them.
function! s:give_way() abort
  if !s:groups
    for buffer in keys(s:states)
      call s:place(str2nr(buffer))
    endfor
  endif
endfunction

function! s:visible() abort
  let buffers = {}
  for info in getwininfo()
    let buffers[info.bufnr] = 1
  endfor
  for buffer in keys(buffers)
    call s:fetch(str2nr(buffer))
  endfor
endfunction

function! guttergossip#start() abort
  if s:opt('enabled', 1)
    call s:enable()
  endif
endfunction

function! s:enable() abort
  if !executable('git')
    return
  endif
  let s:on = 1
  call s:highlights()
  call s:define()
  augroup guttergossip
    autocmd!
    autocmd BufReadPost * call s:read(str2nr(expand('<abuf>')))
    autocmd BufEnter,BufWritePost,FileChangedShellPost * call s:fetch(str2nr(expand('<abuf>')))
    autocmd TextChanged,TextChangedI,InsertLeave * call s:later(bufnr('%'))
    autocmd CursorHold * call s:rest(bufnr('%'))
    autocmd FocusGained,ShellCmdPost * call s:visible()
    autocmd BufUnload * call s:forget(str2nr(expand('<abuf>')))
    autocmd ColorScheme * call s:highlights()
    autocmd User BranchManagerChanged call s:visible()
    autocmd User LspkitDiagnostics call s:give_way()
  augroup END
  call s:visible()
endfunction

function! s:disable() abort
  let s:on = 0
  augroup guttergossip
    autocmd!
  augroup END
  for buffer in keys(s:states)
    call s:forget(str2nr(buffer))
  endfor
endfunction

" ---------------------------------------------------------------- functions

" Take the options into account again.
function! guttergossip#refresh(...) abort
  if s:on
    call s:disable()
  endif
  call guttergossip#start()
  if get(g:, 'loaded_statusquo', 0)
    call statusquo#redraw()
  endif
endfunction

" :GutterGossip [next|previous]
function! guttergossip#command(what) abort
  if a:what ==# ''
    let g:guttergossip_enabled = !s:on
    call guttergossip#refresh()
    if g:guttergossip_enabled && !s:on
      call s:warn('git is not installed')
    endif
  elseif a:what ==# 'next' || a:what ==# 'previous'
    call guttergossip#move(a:what ==# 'next' ? 1 : -1)
  else
    call s:warn('unknown command "' . a:what . '" (next or previous)')
  endif
endfunction

" Go to the change that is {delta} changes further.
function! guttergossip#move(delta) abort
  let hunks = guttergossip#hunks()
  let line = line('.')
  let ahead = a:delta > 0 ? filter(copy(hunks), 'v:val[0] > line') : reverse(filter(copy(hunks), 'v:val[0] < line'))
  if empty(ahead)
    return s:warn(empty(hunks) ? 'no change in this file' : 'no more changes')
  endif
  normal! m'
  call cursor(ahead[min([abs(a:delta), len(ahead)]) - 1][0], 1)
  normal! ^
endfunction

" [first line, last line] of each change of a buffer.
function! guttergossip#hunks(...) abort
  return copy(get(get(s:states, a:0 ? a:1 : bufnr('%'), {}), 'hunks', []))
endfunction

" The number of lines [added, changed, removed] in a buffer.
function! guttergossip#count(...) abort
  return copy(get(get(s:states, a:0 ? a:1 : bufnr('%'), {}), 'count', [0, 0, 0]))
endfunction

" "+3 ~1 -2" for the status line, '' without changes.
function! guttergossip#text() abort
  let texts = []
  for [mark, number] in [['+', guttergossip#count()[0]], ['~', guttergossip#count()[1]], ['-', guttergossip#count()[2]]]
    if number
      call add(texts, mark . number)
    endif
  endfor
  return join(texts)
endfunction

" For vim-status-quo.
function! guttergossip#part() abort
  return s:opt('status', 0) ? guttergossip#text() : ''
endfunction

let &cpo = s:save_cpo
unlet s:save_cpo
