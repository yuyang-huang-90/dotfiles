-- Set git config for lazy.nvim to work properly
vim.env.GIT_CONFIG_COUNT = '1'
vim.env.GIT_CONFIG_KEY_0 = 'init.defaultRefFormat'
vim.env.GIT_CONFIG_VALUE_0 = 'files'

-- BASIC CONFIG
--
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

vim.opt.backspace = 'indent,eol,start' -- allow backspacing over everything in insert mode
vim.opt.clipboard = 'unnamedplus'      -- use system clipboard
vim.opt.mouse = 'a'

-- ENCODING
vim.opt.encoding = 'utf-8'
vim.opt.fileencoding = 'utf-8'
vim.opt.fileencodings = 'utf-8,shift_jis,iso-2022-jp,gbk,euc-jp'

-- INDENTATION
vim.opt.autoindent = true
vim.opt.tabstop = 2
vim.opt.softtabstop = 2
vim.opt.shiftwidth = 2
vim.opt.expandtab = true -- use spaces instead of tabs
vim.opt.smarttab = true

-- SEARCH
vim.opt.showmatch = true  -- show matching brackets
vim.opt.ignorecase = true -- ignore case in search patterns
vim.opt.smartcase = true  -- override ignorecase if pattern has uppercase letters
vim.opt.incsearch = true  -- show search results as you type
vim.opt.hlsearch = true   -- highlight all search matches

-- UI & APPEARANCE
vim.opt.number = true              -- show line numbers
vim.opt.wrap = true                -- enable word wrap
vim.opt.textwidth = 0              -- don't hard-wrap lines globally
vim.opt.colorcolumn = '80'         -- show preferred line length
vim.opt.cursorline = true          -- highlight the current line
vim.opt.termguicolors = true       -- enable 24-bit RGB colors
vim.opt.signcolumn = 'yes'
vim.opt.scrolloff = 8

-- BEHAVIOR
vim.opt.autoread = true   -- automatically refresh the contents if file changed
vim.opt.exrc = true       -- load trusted .nvim.lua from cwd and parent directories
vim.opt.backup = false    -- no backup files
vim.opt.undofile = true   -- keep undo history across Neovim restarts
vim.opt.updatetime = 300   -- faster update time for plugins like git-gutter
vim.opt.timeoutlen = 500   -- time to wait for a mapped sequence to complete
vim.opt.ttimeoutlen = 100  -- time to wait for a key code sequence
vim.opt.list = true        -- show invisible characters
vim.opt.listchars = {
  extends = '>',
  precedes = '<',
  tab = '> ',
  trail = '.',
}

-- Make autoread more reliable by checking for file changes on various events
vim.api.nvim_create_autocmd({ 'FocusGained', 'BufEnter', 'CursorHold', 'CursorHoldI' }, {
  pattern = '*',
  callback = function()
    -- Don't run checktime in command-line mode or command-line window
    if vim.fn.mode() ~= 'c' and vim.fn.getcmdwintype() == '' then
      vim.cmd('checktime')
    end
  end,
})

-- Notify when file changes are detected
vim.api.nvim_create_autocmd('FileChangedShellPost', {
  pattern = '*',
  callback = function()
    vim.notify('File changed on disk. Buffer reloaded.', vim.log.levels.WARN)
  end,
})

-- Ensure filetype detection runs when the first file is opened after startup.
vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufNewFile' }, {
  callback = function(args)
    if vim.bo[args.buf].filetype ~= '' then
      return
    end

    local filetype = vim.filetype.match({ buf = args.buf })
    if filetype then
      vim.api.nvim_buf_call(args.buf, function()
        vim.cmd('setfiletype ' .. filetype)
      end)
    end
  end,
})

-- Disable textwidth and wrap for opencode windows
vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'opencode_output', 'opencode_input' },
  callback = function()
    vim.opt_local.textwidth = 0
    vim.opt_local.wrap = false
    vim.opt_local.formatoptions:remove('t')
  end,
})

-- Python uses 4-space indentation by convention.
vim.api.nvim_create_autocmd('FileType', {
  pattern = 'python',
  callback = function()
    vim.opt_local.tabstop = 4
    vim.opt_local.softtabstop = 4
    vim.opt_local.shiftwidth = 4
  end,
})

-- Use Linux kernel commit message wrapping for git commit buffers
vim.api.nvim_create_autocmd('FileType', {
  pattern = 'gitcommit',
  callback = function()
    vim.opt_local.textwidth = 75
    vim.opt_local.colorcolumn = '76'
    vim.opt_local.formatoptions:append('t')
  end,
})

-- Sets up the Kernel environment
local function set_kernel_env()
  vim.opt_local.tabstop = 8
  vim.opt_local.shiftwidth = 8
  vim.opt_local.softtabstop = 0
  vim.opt_local.textwidth = 80
  vim.opt_local.expandtab = false
  vim.notify("Kernel environment enabled.")
end


-- Keymap to enable the Kernel environment
vim.keymap.set('n', '<leader>k', set_kernel_env, { desc = "Enable Kernel Environment" })

-- =============================================================================
-- || KEYMAPS
-- =============================================================================
-- For a better keymap experience, see `:help vim.keymap.set()`
local map = vim.keymap.set

-- General
map('n', 'Q', 'gq', { desc = 'Format with gq' })
map({ 'n', 'i' }, '<C-s>', '<cmd>silent! write<CR>', { desc = 'Save' })
map('n', 'mp', ':bp<CR>', { desc = 'Previous Buffer', silent = true })
map('n', 'mn', ':bn<CR>', { desc = 'Next Buffer', silent = true })

-- Quick Close/Escape
-- 'v' already covers select ('s') and visual-only ('x'); skip 'o' and 'l' (rarely active).
local quick_modes = { 'n', 'i', 'v', 'c', 't' }
map(quick_modes, '<C-k>', '<cmd>close<CR>', { desc = 'Quick Close Window' })
map(quick_modes, '<C-c>', '<Esc>', { desc = 'Quick Escape' })

-- LSP keymaps
vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(args)
    map('n', '<C-g>', vim.lsp.buf.references, {
      buffer = args.buf,
      desc = 'LSP References',
    })
  end,
})


-- =============================================================================
-- || PLUGINS (using lazy.nvim)
-- =============================================================================
-- See https://github.com/folke/lazy.nvim for more information
-- Install the plugin manager on first launch
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if vim.fn.isdirectory(lazypath) == 0 then
  local clone = vim.system({
    "git", "clone", "--filter=blob:none", "--branch=stable",
    "https://github.com/folke/lazy.nvim.git", lazypath,
  }, { text = true }):wait()
  if clone.code ~= 0 then
    error("Could not install lazy.nvim: " .. clone.stderr)
  end
end
vim.opt.rtp:prepend(lazypath)

-- Load local plugins if they exist (untracked file: ~/.config/nvim/lua/local-plugins.lua)
local local_plugins = {}
-- Not require(): it also searches the current directory and would run a
-- local-plugins.lua from any repository nvim is started in.
local has_local, local_spec = pcall(dofile, vim.fn.stdpath("config") .. "/lua/local-plugins.lua")
if has_local and type(local_spec) == "table" then
  local_plugins = local_spec
end

-- Setup lazy.nvim
local treesitter_parsers = {
  'c', 'cpp', 'lua', 'vim', 'vimdoc', 'query',
  'python', 'java', 'kotlin', 'scala',
  'rust', 'go', 'bash',
  'javascript', 'typescript', 'tsx',
  'markdown', 'markdown_inline',
}

require("lazy").setup({
  spec = {
    {
      "folke/tokyonight.nvim",
      lazy = false,
      priority = 1000,
      config = function()
        vim.cmd.colorscheme("tokyonight")
      end,
    },
    -- Notification plugin
    {
      'rcarriga/nvim-notify',
      event = "VeryLazy",
      config = function()
        local notify = require("notify")
        notify.setup({
          timeout = 3000,
          max_width = 50,
          stages = "fade",
        })
        vim.notify = notify
      end,
    },
    { 'tpope/vim-surround' },
    { 'windwp/nvim-autopairs', event = "InsertEnter", opts = {} },
    {
      'lukas-reineke/indent-blankline.nvim',
      event = { "BufReadPost", "BufNewFile" },
      main = 'ibl',
      opts = {}
    },
    { 'echasnovski/mini.trailspace', version = '*', opts = {} },
    {
      "nmac427/guess-indent.nvim",
      event = { "BufReadPost", "BufNewFile" },
      opts = {}
    },
    -- treesitter (main branch)
    {
      'nvim-treesitter/nvim-treesitter',
      branch = 'main',
      lazy = false,
      build = ':TSUpdate',
      config = function()
        require('nvim-treesitter').install(treesitter_parsers)

        vim.api.nvim_create_autocmd('FileType', {
          pattern = {
            'c', 'cpp', 'lua', 'vim', 'help', 'query',
            'python', 'java', 'kotlin', 'scala',
            'rust', 'go', 'sh', 'bash',
            'javascript', 'typescript',
            'javascriptreact', 'typescriptreact',
            'markdown',
          },
          callback = function()
            vim.treesitter.start()
          end,
        })
      end,
    },
    {
      'MeanderingProgrammer/render-markdown.nvim',
      ft = { 'markdown' },
      dependencies = { 'nvim-treesitter/nvim-treesitter' },
      opts = {},
    },
    -- Align CSV/TSV columns with virtual text (file on disk is unchanged)
    {
      'hat0uma/csvview.nvim',
      ft = { 'csv', 'tsv' },
      opts = {
        view = { display_mode = 'border' },
      },
      config = function(_, opts)
        require('csvview').setup(opts)
        vim.api.nvim_create_autocmd('FileType', {
          pattern = { 'csv', 'tsv' },
          callback = function()
            require('csvview').enable()
          end,
        })
      end,
    },
    -- telescope
    {
      'nvim-telescope/telescope.nvim',
      version = '*',
      cmd = 'Telescope',
      keys = {
        { '<leader>f', function() require('telescope.builtin').find_files() end, desc = 'Telescope Find Files' },
        { '<leader>r', function() require('telescope.builtin').live_grep() end, desc = 'Telescope Live Grep' },
        { '<leader>b', function() require('telescope.builtin').buffers() end, desc = 'Telescope Buffers' },
        { '<leader>l', function() require('telescope.builtin').current_buffer_fuzzy_find() end, desc = 'Telescope Buffer Fuzzy Search' },
      },
      dependencies = {
        'nvim-lua/plenary.nvim',
        {
          'nvim-telescope/telescope-fzf-native.nvim',
          build = 'make',
        },
      },
      config = function()
        local telescope = require('telescope')
        telescope.setup({
          defaults = {
            sorting_strategy = 'ascending',
            layout_config = {
              horizontal = { preview_width = 0.5 },
            },
            winblend = 0,
            preview = { treesitter = false },
          },
          extensions = {
            fzf = {
              fuzzy = true,
              override_generic_sorter = true,
              override_file_sorter = true,
              case_mode = 'smart_case',
            },
          },
        })
        telescope.load_extension('fzf')
      end,
    },
    -- nvim-tree
    {
      'nvim-tree/nvim-tree.lua',
      version = '*', -- or pin to a specific release
      config = function()
        require('nvim-tree').setup({
          disable_netrw = true,
          hijack_netrw = false,
          sort_by = 'case_sensitive',
          view = {
            width = 30,
          },
          renderer = {
            group_empty = true,
            icons = {
              show = {
                git = true,
                folder = true,
                file = true,
                folder_arrow = true,
              },
            },
          },
          filters = {
            dotfiles = true,
            git_ignored = false,
          },
          update_focused_file = {
            enable = true,
          },
        })

        map('n', '<leader>e', function()
          require('nvim-tree.api').tree.toggle({ focus = true, find_file = true })
        end, { desc = 'Toggle NvimTree' })
      end,
    },
    -- LSP
    {
      "mason-org/mason-lspconfig.nvim",
      event = { "BufReadPost", "BufNewFile" },
      dependencies = {
        { "mason-org/mason.nvim", opts = {} },
        "neovim/nvim-lspconfig",
      },
      config = function()
        -- mason ships no prebuilt clangd for aarch64 Linux, so install it with
        -- apt there and enable the system binary instead.
        local is_arm64 = vim.uv.os_uname().machine == "aarch64"

        local mason_lspconfig = require("mason-lspconfig")
        mason_lspconfig.setup({
          ensure_installed = is_arm64
            and { "pyright", 'ts_ls', "marksman" }
            or { "pyright", "clangd", 'ts_ls', "marksman" },
        })

        if is_arm64 then
          vim.lsp.enable("clangd")
        end
      end,
    },
    -- Formatter plugin
    {
      "stevearc/conform.nvim",
      event = { "BufWritePre" },
      cmd = { "ConformInfo" },
      opts = {
        formatters_by_ft = {
          java = { "google-java-format" },
          python = { "black" },
          typescript = { "prettier" },
          typescriptreact = { "prettier" },
        },
        format_on_save = false,
        -- Configure google-java-format to use AOSP style (4-space indent)
        formatters = {
          ["google-java-format"] = {
            prepend_args = { "--aosp" },
          },
        },
      },
      init = function()
        -- Use conform for gq formatting.
        -- All other languages use vim's default formatting
        vim.api.nvim_create_autocmd('FileType', {
          pattern = { 'java', 'python', 'typescript', 'typescriptreact' },
          callback = function()
            vim.bo.formatexpr = "v:lua.require'conform'.formatexpr()"
          end,
        })
      end,
    },
    {
      "hrsh7th/nvim-cmp",
      event = "InsertEnter",
      dependencies = {
        "hrsh7th/cmp-nvim-lsp",
        "hrsh7th/cmp-buffer",
        "hrsh7th/cmp-path",
        "L3MON4D3/LuaSnip",
        "saadparwaiz1/cmp_luasnip",
      },
      config = function()
        local cmp = require("cmp")
        local luasnip = require("luasnip")

        cmp.setup({
          snippet = {
            expand = function(args)
              luasnip.lsp_expand(args.body)
            end,
          },
          mapping = cmp.mapping.preset.insert({
            ["<C-Space>"] = cmp.mapping.complete(),
            ["<CR>"] = cmp.mapping.confirm({ select = true }),
            ["<Tab>"] = cmp.mapping.select_next_item(),
            ["<S-Tab>"] = cmp.mapping.select_prev_item(),
          }),
          sources = cmp.config.sources({
            { name = "nvim_lsp" },
            { name = "luasnip" },
            { name = "buffer" },
            { name = "path" },
          }),
        })
      end,
    },
    {
      'github/copilot.vim',
      config = function()
        vim.g.copilot_no_tab_map = true
        -- Disable npx to use the bundled language server instead (avoids corporate npm registry issues)
        vim.g.copilot_version = false
        map('i', '<C-l>', 'copilot#Accept("<CR>")', { expr = true, replace_keycodes = false, desc = "Accept Copilot" })
      end,
    },
    -- gitsigns for git change markers
    {
      'lewis6991/gitsigns.nvim',
      event = { "BufReadPost", "BufNewFile" },
      opts = {
        signs = {
          add          = { text = '+' },
          change       = { text = '~' },
          delete       = { text = '_' },
          topdelete    = { text = '‾' },
          changedelete = { text = '~' },
        },
      },
    },
    -- Fast motion / jumping (Modern EasyMotion alternative)
    {
      "folke/flash.nvim",
      event = "VeryLazy",
      ---@type Flash.Config
      opts = {},
      -- stylua: ignore
      keys = {
        { "<leader>s", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash" },
        { "S", mode = { "n", "x", "o" }, function() require("flash").treesitter() end, desc = "Flash Treesitter" },
        { "r", mode = "o", function() require("flash").remote() end, desc = "Remote Flash" },
        { "R", mode = { "o", "x" }, function() require("flash").treesitter_search() end, desc = "Treesitter Search" },
        { "<c-s>", mode = { "c" }, function() require("flash").toggle() end, desc = "Toggle Flash Search" },
      },
    },
    -- Keymap helper
    {
      "folke/which-key.nvim",
      event = "VeryLazy",
      opts = {}
    },
    -- Statusline
    {
      'nvim-lualine/lualine.nvim',
      event = "VeryLazy",
      dependencies = { 'nvim-tree/nvim-web-devicons' },
      opts = {
        options = {
          theme = 'tokyonight',
        }
      }
    },
    -- Bufferline (Tab bar)
    {
      'akinsho/bufferline.nvim',
      event = "VeryLazy",
      version = "*",
      dependencies = { 'nvim-tree/nvim-web-devicons' },
      opts = {
        options = {
          offsets = {
            {
              filetype = "NvimTree",
              text = "File Explorer",
              text_align = "left",
              separator = true
            }
          }
        }
      }
    },
    local_plugins,
  },
  -- Configure any other settings here. See the documentation for more details.
  -- colorscheme that will be used when installing plugins.
  install = { colorscheme = { "habamax" } },
  -- automatically check for plugin updates
  checker = { enabled = false },
})
