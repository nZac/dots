-- Ignored/hidden files or directories that should still show up in <leader>ff (listed first).
-- Matched by name at any depth (up to max_depth) below the picker's cwd.
local extra_ignored = { "mise.local.toml", ".github" }
local max_depth = 5
local skip_dirs = { node_modules = true, [".git"] = true, target = true, dist = true, build = true, [".venv"] = true }

return {
	"folke/snacks.nvim",
	opts = {
		picker = {
			sources = {
				files = {
					finder = function(opts, ctx)
						local default = require("snacks.picker.source.files").files(opts, ctx)
						local cwd = vim.fs.normalize(opts.cwd or vim.uv.cwd() or ".")
						local wanted = {}
						for _, n in ipairs(extra_ignored) do
							wanted[n] = true
						end

						local function emit(cb, rel)
							cb({ file = rel, text = rel, cwd = cwd })
						end

						return function(cb)
							local dirs = {}
							local function in_dir(rel)
								for _, d in ipairs(dirs) do
									if rel:sub(1, #d + 1) == d .. "/" then
										return true
									end
								end
							end

							for path, type in
								vim.fs.dir(cwd, {
									depth = max_depth,
									skip = function(dir)
										return not skip_dirs[vim.fs.basename(dir)]
									end,
								})
							do
								local base = vim.fs.basename(path)
								if not in_dir(path) and wanted[base] then
									if type == "directory" then
										table.insert(dirs, path)
									elseif type == "file" then
										emit(cb, path)
									end
								elseif in_dir(path) and type == "file" then
									emit(cb, path)
								end
							end
							return default(cb)
						end
					end,
				},
			},
		},
	},
}
