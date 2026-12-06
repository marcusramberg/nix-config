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
    extensions = {
      cli = { install_dir = "~/bin/" },
      present = { width = 90 },
      quickadd = true,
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
    },
  },
}
