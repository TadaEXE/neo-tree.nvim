local renderer = require("neo-tree.ui.renderer")
local file_items = require("neo-tree.sources.common.file-items")
local log = require("neo-tree.log")
local git = require("neo-tree.git")
local manager = require("neo-tree.sources.manager")

local M = {}

local find_repos = function(root_dir)
  local tree = manager.get_state("filesystem").tree
  if tree == nil then
    return { root_dir }
  end

  local nodes = tree.nodes.by_id
  local repos = {}
  for _, node in pairs(nodes) do
    if node.type == "directory" then
      local git_node = nodes[node.path .. '/.git']
      if git_node ~= nil and git_node.type == "directory" then
        table.insert(repos, node.path)
      end
    end
  end

  return { repos }
end

---Get a table of all open buffers, along with all parent paths of those buffers.
---The paths are the keys of the table, and all the values are 'true'.
---@param state neotree.State
M.get_git_status = function(state)
  if state.loading then
    return
  end
  state.loading = true
  local status_lookup, project_root = git.status(state.git_base, true, state.path)
  state.path = project_root or state.path or vim.fn.getcwd()
  local context = file_items.create_context()
  context.state = state

  local repos = find_repos(state.path)
  for repo in repos do
    local root = file_items.create_item(context, repo, "directory") --[[@as neotree.FileItem.Directory]]
    root.name = vim.fn.fnamemodify(root.path, ":~")
    root.loaded = true
    root.search_pattern = state.search_pattern
    context.folders[root.path] = root

    for path, status in pairs(status_lookup) do
      local success, item = pcall(file_items.create_item, context, path, "file") --[[@as neotree.FileItem.File]]
      item.status = status
      if success then
        item.extra = {
          git_status = status,
        }
      else
        log.error("Error creating item for " .. path .. ": " .. item)
      end
    end

    state.git_status_lookup = status_lookup
    state.default_expanded_nodes = {}
    for id, _ in pairs(context.folders) do
      table.insert(state.default_expanded_nodes, id)
    end
    file_items.advanced_sort(root.children, state)
  end
  -- Create root folder
  renderer.show_nodes(repos, state)
  state.loading = false
end

return M
