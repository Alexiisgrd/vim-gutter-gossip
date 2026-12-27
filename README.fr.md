# vim-gutter-gossip

[English](README.md) | Français

**Des marques dans la marge pour les lignes ajoutées, modifiées et supprimées**
depuis Git. Pour tous les Vim depuis 8.0.

![les marques](assets/demo.gif)

```
+   ajoutée            _   lignes supprimées dessous
~   modifiée           ^   lignes supprimées au-dessus de la première
~_  modifiée, et lignes supprimées dessous
```

- **Pendant que vous tapez** : pas besoin d'écrire le fichier.
- **Jamais gênant** : Git tourne en arrière-plan, Vim ne l'attend pas.
- **Lecture seule** : rien n'est écrit dans votre dépôt.
- **Votre référence** : ce qui est indexé, ou le dernier commit.
- **De changement en changement** avec une commande, ou des touches de votre
  choix.
- **Marche avec**
  [vim-status-quo](https://github.com/Alexiisgrd/vim-status-quo), qui peut
  montrer `+3 ~1 -2`, et [vim-tuner](https://github.com/Alexiisgrd/vim-tuner)
  pour les options. Aucun de ces plugins n'est nécessaire.
- **Les erreurs d'abord** : sur une ligne avec une erreur de
  [vim-lspkit](https://github.com/Alexiisgrd/vim-lspkit), c'est son signe qui
  s'affiche, pas la marque.
- **ASCII simple**, dans les couleurs de votre thème.
- Testé sur Vim 8.0.0000 et sur Vim 9.

## Captures d'écran

| Avec le nombre de lignes dans vim-status-quo | Vim 8.0.0000, seul |
| --- | --- |
| ![avec la barre d'état](assets/status.png) | ![Vim 8.0](assets/vim80.png) |

Les options dans vim-tuner :

![tuner](assets/tuner.png)

## Installation

Le dépôt suit l'organisation habituelle des plugins : toutes les méthodes
conviennent.

### [Pathogen](https://github.com/tpope/vim-pathogen)

```sh
cd ~/.vim/bundle
git clone https://github.com/Alexiisgrd/vim-gutter-gossip.git
```

Lancez ensuite `:Helptags` une fois pour créer les index de l'aide.

### Paquets natifs de Vim 8

Aucun gestionnaire de plugins n'est nécessaire (voir `:help packages`) :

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

Puis `:PlugInstall`.

### [Vundle](https://github.com/VundleVim/Vundle.vim)

```vim
Plugin 'Alexiisgrd/vim-gutter-gossip'
```

Puis `:PluginInstall`.

### [minpac](https://github.com/k-takata/minpac)

```vim
call minpac#add('Alexiisgrd/vim-gutter-gossip')
```

Puis `:call minpac#update()`.

### [dein.vim](https://github.com/Shougo/dein.vim)

```vim
call dein#add('Alexiisgrd/vim-gutter-gossip')
```

Puis `:call dein#install()`.

### À la main

Copiez `plugin/`, `autoload/` et `doc/` dans `~/.vim/` (ou `vimfiles\` sous
Windows), puis lancez `:helptags ~/.vim/doc`.

Git doit aussi être installé.

## Utilisation

Les marques sont là tout de suite, dans les fichiers que Git suit.

| Commande | Effet |
| --- | --- |
| `:GutterGossip next` | aller au changement suivant |
| `:GutterGossip previous` | aller au changement précédent |
| `:GutterGossip` | cacher les marques, ou les montrer de nouveau |

Aucune touche n'est prise. Par exemple :

```vim
nmap ]g <Plug>(guttergossip-next)
nmap [g <Plug>(guttergossip-previous)
```

La marge s'ouvre avec la première marque. Pour la garder toujours ouverte :

```vim
set signcolumn=yes
```

## Configuration

Les valeurs par défaut :

```vim
let g:guttergossip_enabled = 1
let g:guttergossip_base = 'index'       " ou 'head' : le dernier commit
let g:guttergossip_added = '+'
let g:guttergossip_changed = '~'
let g:guttergossip_removed = '_'
let g:guttergossip_status = 0           " 1 : +3 ~1 -2 dans vim-status-quo
let g:guttergossip_delay = 300          " millisecondes après la dernière touche
let g:guttergossip_max_lines = 20000    " pas de marques au-delà
```

Dans votre propre barre d'état :

```vim
set statusline=%f\ %{guttergossip#text()}
```

Après un `git add` ou un `git commit` dans un autre terminal, les marques sont
mises à jour quand vous revenez dans Vim, ou quelques secondes après votre
prochain mouvement. Tout le reste est dans `:help guttergossip@fr`.

## Lancer les tests

```sh
test/run.sh                 # avec le vim de votre PATH
test/run.sh /path/to/vim    # avec un autre Vim, par exemple un Vim 8.0.0000
```

## Licence

MIT, voir [LICENSE](LICENSE).
