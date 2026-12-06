# Sources

What crew's quality gates and Pro-plan defaults are based on. Plan: `.claude/plans/2026-12-06-quality-gates.md`.

| Source | Used for |
|---|---|
| [Introducing Strands Factory](https://strandsagents.com/blog/introducing-strands-factory/) | deterministic risk rules before review, base-vs-head test runs, at most two review rounds, decision log |
| Dex Horthy, "12 Factor Factories" talk; [Slop manifesto](https://slopmanifesto.com) ([gist](https://gist.github.com/dexhorthy/4cc96f01be5b1208519e75dad250a948)) | back pressure: checks before people; a mistake seen twice becomes a guardrail |
| Grokbot talk (Potato) | every correction becomes a lint rule, test or API change; prose last |
| [SlopCodeBench](https://arxiv.org/abs/2603.24755) ([scbench.ai](https://scbench.ai)) | quality prompts do not stop erosion over iterations; measure instead |
| [Using linters to direct agents](https://factory.com/using-linters-to-direct-agents), [Factory-AI/eslint-plugin](https://github.com/Factory-AI/eslint-plugin) | lint rules as agent steering |
| [dmmulroy/anti-slop](https://github.com/dmmulroy/anti-slop), [cloudflare/oxlint-config](https://github.com/cloudflare/oxlint-config) | JS/TS lint presets `crew-init` suggests |
| [Claude Code costs](https://code.claude.com/docs/en/costs), [Pro usage limits](https://support.claude.com/en/articles/11145838) | shared 5h and weekly limits; `max_parallel`, usage pause |
| [kunchenguid/axi](https://github.com/kunchenguid/axi) | truncation hints, definitive empty states, next-step lines |
| [antithesishq/bombadil](https://github.com/antithesishq/bombadil) | later: property-based UI testing |
