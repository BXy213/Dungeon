# Repository Instructions

<!-- project-context-maintainer:start -->
## Project Context Maintenance

This repository has opted into `$project-context-maintainer`.

Git tracks `AGENTS.md`, `docs/PROJECT_CONTEXT.md`, and `docs/PROJECT_SNAPSHOT.md`. The `.codex/` directory and other Markdown files directly under `docs/` are local and ignored. Keep plans and authoring notes local. Do not force-add them or change the ignore rules without an explicit request.

At the start of any Codex session in this repository, automatically bootstrap project understanding before answering architecture-sensitive questions or making changes. Do not wait for the user to ask for this.

Bootstrap sequence:

1. Read this `AGENTS.md`.
2. Read `.codex/project-maintenance.json`.
3. Read `docs/PROJECT_CONTEXT.md`.
4. Read `docs/PROJECT_SNAPSHOT.md`.
5. Use those docs as the project map, then inspect source files as needed for the task.

For planning or encounter authoring, consult `docs/ROADMAP.md` or `docs/ENCOUNTER_AUTHORING.md` when present. Neither file is required in a fresh clone.

When modifying source, config, scenes, resources, build files, or project structure:

- Update `docs/PROJECT_CONTEXT.md` if behavior, architecture, workflows, module responsibilities, commands, or important constraints changed.
- Regenerate `docs/PROJECT_SNAPSHOT.md` with:

```bash
python "C:/Users/yangbo.ran/.codex/skills/project-context-maintainer/scripts/update_project_snapshot.py" --project .
```

- Optionally check for likely documentation omissions with:

```bash
python "C:/Users/yangbo.ran/.codex/skills/project-context-maintainer/scripts/check_project_docs.py" --project .
```

- In the final response, state whether project docs were updated or why no doc update was needed.
<!-- project-context-maintainer:end -->
