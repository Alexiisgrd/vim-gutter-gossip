" guttergossip.vim - mark the lines added, changed and removed since Git
" Requires: Vim 8.0 or later with +signs, +job and +timers, and git.
" License:  MIT (see LICENSE)

if exists('g:loaded_guttergossip') || &compatible || v:version < 800
      \ || !has('signs') || !has('job') || !has('timers')
  finish
endif
let g:loaded_guttergossip = 1

let s:save_cpo = &cpo
set cpo&vim

command! -bar -nargs=? -complete=customlist,s:complete GutterGossip call guttergossip#command(<q-args>)

function! s:complete(lead, line, pos) abort
  return filter(['next', 'previous'], 'stridx(v:val, a:lead) == 0')
endfunction

nnoremap <silent> <Plug>(guttergossip-next)     :<C-u>call guttergossip#move(v:count1)<CR>
nnoremap <silent> <Plug>(guttergossip-previous) :<C-u>call guttergossip#move(-v:count1)<CR>

" "+3 ~1 -2" in vim-status-quo, when g:guttergossip_status is set. This only
" fills a dictionary: the plugin is not needed.
if !exists('g:statusquo_parts')
  let g:statusquo_parts = {}
endif
if type(g:statusquo_parts) == type({}) && !has_key(g:statusquo_parts, 'changes')
  let g:statusquo_parts['changes'] = {'text': 'guttergossip#part', 'side': 'left', 'priority': 35}
endif

" Wait for the vimrc and the other plugins.
if v:vim_did_enter
  call guttergossip#start()
else
  augroup guttergossip_start
    autocmd!
    autocmd VimEnter * call guttergossip#start()
  augroup END
endif

" Options shown in vim-tuner (:Tuner), if it is there.
if !exists('g:tuner_registry')
  let g:tuner_registry = {}
endif
let g:tuner_registry['vim-gutter-gossip'] = {
      \ 'description': 'Marks for the lines added, changed and removed since Git (:GutterGossip).',
      \ 'description_fr': 'Marques des lignes ajoutees, modifiees et supprimees depuis Git (:GutterGossip).',
      \ 'options': [
      \   {'name': 'guttergossip_enabled', 'type': 'bool', 'default': 1, 'on_change': 'guttergossip#refresh',
      \    'description': 'Show the marks.',
      \    'description_fr': 'Montrer les marques.'},
      \   {'name': 'guttergossip_base', 'type': 'choice', 'default': 'index', 'choices': ['index', 'head'],
      \    'on_change': 'guttergossip#refresh',
      \    'description': 'Compare with what is staged (index) or with the last commit (head).',
      \    'description_fr': 'Comparer avec ce qui est indexe (index) ou avec le dernier commit (head).'},
      \   {'name': 'guttergossip_added', 'type': 'string', 'default': '+', 'on_change': 'guttergossip#refresh',
      \    'description': 'Mark of an added line, 1 or 2 characters.',
      \    'description_fr': 'Marque d''une ligne ajoutee, 1 ou 2 caracteres.'},
      \   {'name': 'guttergossip_changed', 'type': 'string', 'default': '~', 'on_change': 'guttergossip#refresh',
      \    'description': 'Mark of a changed line.',
      \    'description_fr': 'Marque d''une ligne modifiee.'},
      \   {'name': 'guttergossip_removed', 'type': 'string', 'default': '_', 'on_change': 'guttergossip#refresh',
      \    'description': 'Mark of a line with removed lines below it.',
      \    'description_fr': 'Marque d''une ligne sous laquelle des lignes ont ete supprimees.'},
      \   {'name': 'guttergossip_status', 'type': 'bool', 'default': 0, 'on_change': 'guttergossip#refresh',
      \    'description': 'Show the number of lines, +3 ~1 -2, in vim-status-quo.',
      \    'description_fr': 'Montrer le nombre de lignes, +3 ~1 -2, dans vim-status-quo.'},
      \   {'name': 'guttergossip_delay', 'type': 'number', 'default': 300,
      \    'description': 'Milliseconds without typing before the marks are updated.',
      \    'description_fr': 'Millisecondes sans rien taper avant la mise a jour des marques.'},
      \   {'name': 'guttergossip_max_lines', 'type': 'number', 'default': 20000, 'on_change': 'guttergossip#refresh',
      \    'description': 'No marks in a file with more lines. 0: no limit.',
      \    'description_fr': 'Pas de marques dans un fichier de plus de lignes. 0 : pas de limite.'},
      \ ]}

let &cpo = s:save_cpo
unlet s:save_cpo
