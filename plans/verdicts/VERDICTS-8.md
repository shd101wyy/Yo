# Fable consult #8 (2026-10-30, single Fable 5.1 agent): V2c std-generic exemption drop

## Q1 — diagnostic shape for a std reader that copies T: (a) instantiation-site blame (confidence 0.85)
Already decided by decision 20 (plans/VALUES_BY_DEFAULT.md:1944-1950: per-instantiation error naming xs(i)/get_cloned(i)). A `where(T <: Copy)` bound fires at the same user call with a worse message and is viral (API break). Same shape as B6-b's move-only golden (check-accessor-copy-names-get-cloned).
Help at accessor sites, in order: `xs(i)`, `xs.get_cloned(i)`, `xs.with(i, …)`, then `yo fix <path> --migrate cloned-accessors` (NOT rc-clone).
Conditions: (1) element without Clone → help must not name get_cloned (name xs(i)/with + derive(Clone)); read that golden before --record. (2) add a golden where the copy is two std frames deep; _reported_at_user_call (src/evaluator/calls/function.yo:7788) must anchor at the outermost USER frame. (3) follow-up S3 issue: the message subject leaks std's spelling `(_ptr.add)(index).*`; should read "`ArrayList(Rc(i32)).get` copies its element, a counted handle".

## Q2 — ordering: finish AFTER B8 merges, still before V5 Generation A (confidence 0.9)
Conditions: (1) rebase onto develop after B8 merges (do not stack on B8's WIP branch); regenerate the 614-site sweep with `yo fix ./src --migrate cloned-accessors` on the rebased head; keep only the hand edits. (2) Escape hatch: if B8 slips out of v0.2.74, land the follow-up carrying __yo_ptr_read rewrites of just the deferred bodies and B8 rebases over them. (3) Until it merges: nothing may depend on the exemption; `YO_DEBUG_V2C_JUDGE_STD_GENERIC=1 yo check ./std` stays clean.
