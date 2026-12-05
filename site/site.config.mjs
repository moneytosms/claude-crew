// The one file you edit per project. Everything else reads from here.
// Placeholders are filled by the skill's scripts/init.sh from `git remote`.
const owner = "moneytosms";
const repoName = "claude-crew";

export default {
  name: "claude-crew",
  tagline: "A solo-dev software factory for Claude Code: tickets in, workers you can watch, nothing lands that loses work.",
  description: "Claude Code plugin that turns tickets into watchable workers: one git worktree and Herdr tab per ticket, haiku-first routing with escalation, a live board with cost, and landing that refuses to lose work.",
  owner,
  repoName,
  branch: "main",
  repoUrl: `https://github.com/${owner}/${repoName}`,
  // Project Pages live at https://OWNER.github.io/REPO/. For a custom domain
  // set site to https://docs.example.com and base to "".
  site: `https://${owner}.github.io`,
  base: `/${repoName}`,
  // Shown in the footer. State real constraints (synthetic data, alpha, etc.).
  footnote: "MIT. Tested end to end on macOS; Linux, WSL and Git Bash are untested.",
  // Markdown rendered in place under /guide (repo-relative globs, "!" excludes).
  // No copies: a doc fixed in the repo is fixed on the site at the next build.
  guide: ["docs/**/*.md"],
  guideRoot: "README.md", // becomes /guide/readme
  // custom slugs: the manual is /guide/manual; /guide/ is the hand-built src/pages/guide/index.astro
  guideSlugs: { "docs/guide.md": "manual" },
};
