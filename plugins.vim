vim9script

# plugins.vim - Asynchronous Vim9 Plugin Manager
var plugin_dir = expand('~/.vim/plugged')

g:plugins = [
      \ 'junegunn/fzf',
      \ 'junegunn/fzf.vim',
      \ 'yegappan/lsp',
      \ 'ojroques/vim-oscyank',
      \ 'itchyny/lightline.vim',
      \ 'elixir-editors/vim-elixir',
      \ 'rust-lang/rust.vim',
      \ 'mhinz/vim-signify',
      \ 'aklt/plantuml-syntax',
      \ 'iamcco/markdown-preview.nvim',
      \ 'mgedmin/taghelper.vim',
      \ 'eddy147/gemini.vim',
      \ 'catppuccin/vim'
      \ ]

# 1. Install missing plugins and register them before Vim loads plugins.
def EnsurePlugins(): number
  var installed = 0

  for repo in g:plugins
    var name = split(repo, '/')[-1]->substitute('\.git$', '', '')
    var path = plugin_dir .. '/' .. name

    if !isdirectory(path)
      if !isdirectory(plugin_dir) && mkdir(plugin_dir, 'p') == 0
        echohl ErrorMsg
        echom printf('[plugins.vim] Could not create %s', plugin_dir)
        echohl None
        continue
      endif

      echom printf('[plugins.vim] Installing %s...', repo)
      try
        var output = system(['git', 'clone', '--depth=1',
              \ 'https://github.com/' .. repo .. '.git', path])
        if v:shell_error != 0 || !isdirectory(path)
          echohl ErrorMsg
          echom printf('[plugins.vim] Failed to install %s: %s', repo, trim(output))
          echohl None
          continue
        endif
      catch
        echohl ErrorMsg
        echom printf('[plugins.vim] Failed to install %s: %s', repo, v:exception)
        echohl None
        continue
      endtry
      installed += 1
    endif

    execute 'set runtimepath+=' .. fnameescape(path)
  endfor
  return installed
enddef

EnsurePlugins()

# 2. Explicitly retry missing plugins in a running Vim session.
def InstallMyPlugins()
  if EnsurePlugins() > 0
    echom '[PluginInstall] Restart Vim to load newly installed plugins.'
  endif
enddef

command! PluginInstall InstallMyPlugins()

# 3. Async parallel updates for installed plugins.
def UpdateMyPlugins()
  var active_jobs = 0
  var total = len(g:plugins)

  echom printf('[PluginUpdate] Starting parallel update for %d plugins...', total)

  for repo in g:plugins
    var name = split(repo, '/')[-1]->substitute('\.git$', '', '')
    var path = $'"{plugin_dir}/{name}"'

    if !isdirectory(expand(path[1 : -2]))
      echom printf('[%s] Not installed.', name)
      continue
    endif

    var cmd = $'git -C {path} pull --ff-only --stat=count'
    active_jobs += 1

    job_start(['sh', '-c', cmd], {
      out_cb: (channel, msg) => {
        var clean_msg = substitute(msg, '[\r\n]\+', ' ', 'g')
        if clean_msg !~# 'Already up-to-date' && !empty(clean_msg)
          echom printf('[%s] Updated: %s', name, clean_msg)

          # Auto-helptags on update
          var doc_dir = expand(path[1 : -2]) .. '/doc'
          if isdirectory(doc_dir)
            execute 'helptags ' .. fnameescape(doc_dir)
          endif

          # Auto-rebuild markdown-preview if updated
          if name ==# 'markdown-preview.nvim'
            echom '[markdown-preview.nvim] Rebuilding app binaries...'
            job_start(['sh', '-c', $'cd {path}/app && ./install.sh'])
          endif
        endif
      },
      exit_cb: (job, status) => {
        active_jobs -= 1
        if active_jobs == 0
          echom '[PluginUpdate] All plugins updated!'
        endif
      }
    })
  endfor
enddef

command! PluginUpdate UpdateMyPlugins()
nnoremap <leader>pu :PluginUpdate<CR>
