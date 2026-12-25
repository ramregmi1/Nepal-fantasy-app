export const eventLabels = Object.freeze({
    goal: "Goal",
    assist: "Assist",
    yellow: "Yellow card",
    red: "Red card",
    own_goal: "Own goal",
    penalty_missed: "Penalty missed",
    penalty_saved: "Penalty saved",
    minutes_played: "Minutes played",
    saves: "Saves",
});

export const isTotal = (type) => type === "minutes_played" || type === "saves";

export function eventKey(event) {
    return JSON.stringify([event.player_id, event.type, event.minute ?? null, event.value]);
}

// Build the exact server event payload. Never silently coerce a blank input
// to zero, and never send a duplicate aggregate total.
export function draftEvent(form, roster, types, existing, editIndex = null) {
    if (!Number.isInteger(form.player_id) || !roster.some((p) => p.id === form.player_id))
        throw new Error("Choose a registered player.");
    if (!types.includes(form.type)) throw new Error("Choose an event kind.");
    if (isTotal(form.type)) {
        if (!Number.isInteger(form.value) || form.value < 0 || form.value > 1000)
            throw new Error("Enter a whole total between 0 and 1000.");
        if (existing.some((row, i) => i !== editIndex && row.player_id === form.player_id && row.type === form.type))
            throw new Error("Edit the existing total for this player and event kind.");
        return { player_id: form.player_id, type: form.type, minute: null, value: form.value };
    }
    if (!Number.isInteger(form.minute) || form.minute < 0 || form.minute > 300)
        throw new Error("Enter a whole match minute between 0 and 300.");
    return { player_id: form.player_id, type: form.type, minute: form.minute, value: 1 };
}

export function reviewAssessment(review) {
    if (!review || review.verified || review.submissions?.length !== 2)
        return { ready: false, unresolved: 0, contradictory: false };
    const unresolved = review.conflicts.filter((c) => c.resolved_count === null).length;
    if (unresolved) return { ready: false, unresolved, contradictory: false };

    // Mirror only the structural consistency check (not a scoring formula).
    // The server remains authoritative and checks again inside its lock.
    const tuples = new Map();
    for (const [index, submission] of review.submissions.entries()) {
        for (const event of submission.events) {
            const key = eventKey(event);
            const row = tuples.get(key) ?? { event, counts: [0, 0] };
            row.counts[index]++;
            tuples.set(key, row);
        }
    }
    const decisions = new Map(review.conflicts.map((c) => [eventKey(c.event), c]));
    const totals = new Set();
    for (const [key, row] of tuples) {
        const [a, b] = row.counts;
        const count = a === b ? a : decisions.get(key)?.resolved_count;
        if (!Number.isInteger(count) || count < 0 || (count !== a && count !== b))
            return { ready: false, unresolved: 0, contradictory: true };
        if (!count || !isTotal(row.event.type)) continue;
        const total = JSON.stringify([row.event.player_id, row.event.type]);
        if (count !== 1 || totals.has(total))
            return { ready: false, unresolved: 0, contradictory: true };
        totals.add(total);
    }
    return { ready: true, unresolved: 0, contradictory: false };
}

export function requestError(error) {
    const code = error?.response?.status;
    const message = error?.response?.data?.message;
    const known = [
        "Two independent submissions are required.",
        "Fixture context changed. Reconciliation is required.",
        "Submission is no longer available.",
        "Conflict resolution changed.",
        "Verified events are immutable.",
        "Resolve every conflict first.",
        "Choose only one value for each player total.",
    ];
    if (code === 409 && known.includes(message)) return message;
    if (code === 401 || code === 419) return "Session expired. Return to staff sign-in and reload.";
    if (code === 403) return "This account cannot perform this action.";
    if (code === 503) return "Match event entry is not available yet.";
    if (code === 422) return "The server rejected these values. Review your entry and try again.";
    if (code === 409) return "The match changed. Refresh before continuing.";
    return "The request could not be confirmed. Refresh from the server before retrying.";
}
