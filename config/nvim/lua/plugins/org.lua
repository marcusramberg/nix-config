return {
  "xheisenbugx/org.nvim",
  main = "org",
  lazy = false, -- startup cost is small: heavy modules load on first use
  opts = {
    org_directory = "~/Notes",
    agenda_files = { "~/Notes/**/*.org" },
    default_notes_file = "~/Notes/inbox.org",
    clock = { persist = true },
    export = {
      reveal = { root = "https://cdn.jsdelivr.net/npm/reveal.js", reveal_js_version = 4 },
    },
    todo_keywords = {
      "TODO(t) STRT(s) | DONE(d!)",
      "WAITING(w@/!) | CANCELLED(c@)",
    },
    log_done = true,
    log_into_drawer = true,
    refile = {
      targets = {
        { files = "current", max_level = 1 },
        { files = "agenda", tag = "project" },
        { files = "~/Notes/work/work.org", level = 1 },
      },
    },
    capture = {
      templates = {
        q = {
          description = "Quick task",
          template = "* TODO %^{Task}",
          target = "inbox.org",
          headline = "Inbox",
          immediate_finish = true,
          quickadd = true,
        },
        w = {
          description = "Work task",
          template = "* TODO %^{Task}",
          target = "work/work.org",
          headline = "Tasks",
          immediate_finish = true,
          quickadd = true,
        },
      },
    },
    startup_folded = "show2levels",
    extensions = {
      cli = { install_dir = "~/bin/" },
      diagrams = { render_on_save = true },
      kanban = {
        columns = {
          "TODO",
          { "NEXT", "WAITING", name = "Doing", wip = 3 },
          "DONE",
        },
      },
      lsp = {},
      pomodoro = {},
      present = { width = 90 },
      quickadd = true,
      sidebar = { position = "left" },
      super_agenda = {
        groups = {
          { name = "Today", time_grid = true, date = "today" },
          { name = "Important", priority = "A" },
          { name = "Due soon", deadline = "future", order = 2 },
          { name = "Work", tag = { "work", "office" }, order = 1 },
          { discard = { tag = "someday" } },
          { auto_category = true, order = 9 },
        },
      },
      transclusion = {},
    },
  },
}
