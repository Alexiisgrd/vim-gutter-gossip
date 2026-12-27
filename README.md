# vim-gutter-gossip

English | [French](README.fr.md)

**Marks in the margin for the lines added, changed and removed** since Git. For
every Vim from 8.0 on.

![the marks](assets/demo.gif)

```
+   added              _   lines removed below
~   changed            ^   lines removed above the first line
~_  changed, and lines removed below
```

- **As you type**: no need to write the file.
- **Never in the way**: Git runs in the background, Vim does not wait for it.
- **Read only**: nothing is written in your repository.
- **Your base**: what is staged, or the last commit.
- **From change to change** with a command, or keys of your choice.
- **Works with** [vim-status-quo](https://github.com/Alexiisgrd/vim-status-quo),
  which can show `+3 ~1 -2`, and
  [vim-tuner](https://github.com/Alexiisgrd/vim-tuner) for the options. None of
  these plugins is needed.
- **Errors first**: on a line with an error of
  [vim-lspkit](https://github.com/Alexiisgrd/vim-lspkit), its sign is shown and
  not the mark.
- **Plain ASCII**, in the colors of your color scheme.
- Tested on Vim 8.0.0000 and on Vim 9.

## Screenshots

| With the number of lines in vim-status-quo | Vim 8.0.0000, alone |
| --- | --- |
| ![with the status line](assets/status.png) | ![Vim 8.0](assets/vim80.png) |

The options in vim-tuner:

![tuner](assets/tuner.png)

## Installation

The repository follows the standard plugin layout, so any method works.

### [Pathogen](https://github.com/tpope/vim-pathogen)

```sh
cd ~/.vim/bundle
git clone https://github.com/Alexiisgrd/vim-gutter-gossip.git
```

Then run `:Helptags` once to build the help tags.

### Vim 8 native packages

No plugin manager needed (see `:help packages`):

```sh
mkdir -p ~/.vim/pack/plugins/start
cd ~/.vim/pack/plugins/start
git clone https://github.com/Alexiisgrd/vim-gutter-gossip.git
vim -u NONE -c 'helptags vim-gutter-gossip/doc' -c q
```

### [vim-plug](https://github.com/junegunn/vim-plug)

```vim
Plug 'Alexiisgrd/vim-gutter-gossip'
```

Then `:PlugInstall`.

### [Vundle](https://github.com/VundleVim/Vundle.vim)

```vim
Plugin 'Alexiisgrd/vim-gutter-gossip'
```

Then `:PluginInstall`.

### [minpac](https://github.com/k-takata/minpac)

```vim
call minpac#add('Alexiisgrd/vim-gutter-gossip')
```

Then `:call minpac#update()`.

### [dein.vim](https://github.com/Shougo/dein.vim)

```vim
call dein#add('Alexiisgrd/vim-gutter-gossip')
```

Then `:call dein#install()`.

### Manually

Copy `plugin/`, `autoload/` and `doc/` into `~/.vim/` (or `vimfiles\` on
Windows), then run `:helptags ~/.vim/doc`.

Git has to be installed too.

## Usage

The marks are there at once, in the files that Git tracks.

| Command | Effect |
| --- | --- |
| `:GutterGossip next` | go to the next change |
| `:GutterGossip previous` | go to the previous change |
| `:GutterGossip` | hide the marks, or show them again |

No key is mapped. For example:

```vim
nmap ]g <Plug>(guttergossip-next)
nmap [g <Plug>(guttergossip-previous)
```

The margin opens with the first mark. To keep it open all the time:

```vim
set signcolumn=yes
```

## Configuration

The defaults:

```vim
let g:guttergossip_enabled = 1
let g:guttergossip_base = 'index'       " or 'head': the last commit
let g:guttergossip_added = '+'
let g:guttergossip_changed = '~'
let g:guttergossip_removed = '_'
let g:guttergossip_status = 0           " 1: +3 ~1 -2 in vim-status-quo
let g:guttergossip_delay = 300          " milliseconds after the last key
let g:guttergossip_max_lines = 20000    " no marks in longer files
```

In your own status line:

```vim
set statusline=%f\ %{guttergossip#text()}
```

After a `git add` or a `git commit` in another terminal, the marks are updated
when you come back to Vim, or a few seconds after your next move. Everything
else is in `:help guttergossip`.

## Running the tests

```sh
test/run.sh                 # with the vim in your PATH
test/run.sh /path/to/vim    # with another Vim, e.g. a Vim 8.0.0000 build
```

## License

MIT, see [LICENSE](LICENSE).
