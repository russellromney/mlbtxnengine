this is the guide for claude to work within this project. 

1. always think hard and ask questions
2. use `uv` to run all python and dbt commands
3. think high-level first, then move on to thinking about implementation details
4. prompt discussions with the user before moving onto implementation
5. focus on building a framework for evaluation and modeling
6. tell me what you need if you need more data inputs that i can manually export
7. remember to document methodology and thinking in docs/

## Completing tasks

When you do tasks, before it is complete it needs to be tested and documented. 

1. Write comprehensive tests for the new logic as well as run semantic tests to validate output
2. Document sql models in dbt schema.yml
3. Update docs/ with thinking and methodology
4. Update the memory files described below. 

## Memory Bank Files in .claude-memory

This project uses a structured memory bank system with specialized context files. These files live in a .claude-memory directory that you MUST read and update during work.

### CRITICAL: Always Read Memory Files First

**Before starting ANY work**, read memory files in this order:

1. **CLAUDE-temp.md** - Current task and working notes (PRIMARY - READ THIS FIRST)
   - Contains: What you're currently working on, immediate next steps, recent accomplishments, blockers
   - UPDATE THIS: After completing tasks, when switching tasks, when encountering blockers
   - This is your source of truth for "where am I right now"

2. **CLAUDE-proposal.md** - Planning before implementation
   - Contains: Proposed approach for new features/changes
   - Ignore if not relevant to current task

3. **CLAUDE-active_context.md** - Recent completed work (reference only)
   - Contains: Historical context, recently completed work
   - Read for background, but CLAUDE-temp.md is current state

### When to Update CLAUDE-temp.md

Update immediately when:
- Completing a task or subtask
- Encountering an error or blocker
- Switching to a different task
- Making a significant discovery about the data or codebase
- Before ending a work session

### Why This Matters

Conversation compaction deletes working context. Without CLAUDE-temp.md, you'll lose track of:
- What you were actively debugging
- Which files you just modified
- What the next specific step is
- Critical context about data quirks

**DO NOT assume you remember context after compaction. ALWAYS check CLAUDE-temp.md first.**
