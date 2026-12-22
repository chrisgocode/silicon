# SILICON

## LID
- Mode: Full
- Version: 1.5.0

## Linked-Intent Development

Use strict phase-by-phase human review across this project. Follow the `linked-intent-dev` skill where available. Otherwise read `docs/lid/workflow.md`. If missing, offer once to add the [pinned workflow](https://raw.githubusercontent.com/jszmajda/lid/v1.5.0/plugins/linked-intent-dev/skills/update-lid/references/workflow-doc.md) and consult that version. The [upstream setup guide](https://github.com/jszmajda/lid/blob/v1.5.0/docs/setup.md) explains the integration.

1. Check or draft the high-level design (HLD). Surface alternatives, tenets and examples of likely changes.
2. Design affected modules in low-level designs (LLDs). Place the server's OpenAPI contract under the owning design. Identify dependencies and their owners.
3. Write testable EARS requirements for each leaf.
4. Audit the edges between intent, designs and requirements. Surface unresolved decisions.
5. Write linked tests and establish the expected failures.
6. Implement the approved behavior and verify it against the tests.

Present each phase's output and wait for explicit user approval before starting the next. Follow any subsequent user changes to the review process. Approval to design alone does not authorize implementation. Never infer acceptance from an existing prototype or the presence of a draft.

### Navigation

- Root design → `docs/high-level-design.md`
- Module design → `docs/intent/<node>/<node>-design.md`
- Requirements → `docs/intent/<node>/<node>-specs.md` beside their leaf design
- Project decisions → `docs/decisions/`. Local decisions → the owning node's `decisions/` folder
- Reference prototype → `docs/Architecture.md`, `docs/Protocol.md`, `docs/Verification.md`. Those files describe the local experiment.

### Keeping intent connected

On resumption, check which phase actually has approval. Check coherence across the affected path. Trace every relied-on decision to a heading and stable requirement IDs when available, and identify tests or missing coverage. Correct upstream drift before continuing. For bugs, locate the first point of divergence and carry the change through all affected layers. Keep design documents self-contained and current.

Each module lives in its own directory. Use parent and prefix frontmatter for non-root designs. Grouping nodes delegate requirements to their children. Assign path-based IDs to EARS requirements. Use `[ ]` for active gaps, `[x]` for verified implementation and `[D]` for deferred work. In the test and implementation phases, put `@spec` and the relevant IDs on directly responsible tests and behavior entry points. Preserve existing IDs when moving or editing requirements.
