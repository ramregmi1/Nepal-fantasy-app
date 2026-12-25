<script setup>
import { computed, nextTick, ref } from 'vue'
import { Link, router } from '@inertiajs/vue3'
import axios from 'axios'
import { draftEvent, eventLabels, isTotal, reviewAssessment, requestError } from './match-events.mjs'
import './dashboard.css'
import './match-events.css'

const props = defineProps({ staff: Object, fixtures: Array, eventTypes: Array })
const operator = computed(() => props.staff.role === 'operator')
const selected = ref(null), view = ref(null), busy = ref(false), refreshRequired = ref(false)
const error = ref(''), notice = ref(''), formError = ref('')
const draft = ref([]), editing = ref(null), playerInput = ref(null)
const blank = () => ({player_id: '', type: 'goal', minute: '', value: ''})
const form = ref(blank()), resolution = ref(null), decision = ref(null), dialog = ref(null)
const fixture = computed(() => props.fixtures.find(f => f.id === selected.value))
const assessment = computed(() => reviewAssessment(view.value))
const writable = computed(() => operator.value && view.value?.my_events === null && !busy.value && !refreshRequired.value)
const partial = computed(() => editing.value !== null || form.value.player_id !== '' || form.value.minute !== '' || form.value.value !== '')
const canSubmit = computed(() => writable.value && !partial.value)
const canFinalize = computed(() => !operator.value && assessment.value.ready && !busy.value && !refreshRequired.value && !resolution.value)
const endpoint = () => '/admin/fixtures/' + selected.value + '/events'
const http = {headers: {'Accept': 'application/json', 'X-Requested-With': 'XMLHttpRequest'}, timeout: 15000}
function resetForm() { form.value = blank(); editing.value = null; formError.value = '' }
function playerName(id) { return view.value?.roster.find(p => p.id === id)?.name ?? ('Player #' + id) }
function nepalTime(raw) { const date = new Date(String(raw).replace(' ', 'T') + (/[zZ]|[+-]\\d{2}:?\\d{2}$/.test(String(raw)) ? '' : 'Z')); return Number.isNaN(date.getTime()) ? 'Time unavailable' : new Intl.DateTimeFormat('en-GB', {dateStyle:'medium',timeStyle:'short',timeZone:'Asia/Kathmandu'}).format(date) + ' NPT' }
function description(e) { return playerName(e.player_id) + ' · ' + (eventLabels[e.type] ?? e.type) + ' · ' + (isTotal(e.type) ? 'Total: ' + e.value : e.minute + ' min') }
async function load() {
    if (!selected.value) return
    busy.value = true; error.value = ''; view.value = null
    try {
        const response = await axios.get(endpoint() + (operator.value ? '/entry' : '/review'), http)
        view.value = response.data.data
        if (operator.value && view.value.my_events !== null) { draft.value = []; resetForm() }
        resolution.value = null; refreshRequired.value = false
    } catch (e) { error.value = requestError(e); refreshRequired.value = true }
    finally { busy.value = false }
}
function selectFixture(event) {
    const id = event.target.value ? Number(event.target.value) : null
    if ((draft.value.length || partial.value || resolution.value) && !window.confirm('Discard unsaved changes and switch fixture?')) {
        event.target.value = selected.value ?? ''; return
    }
    selected.value = id; view.value = null; draft.value = []; resetForm(); resolution.value = null
    error.value = ''; notice.value = ''; refreshRequired.value = false
    if (id !== null) load()
}
async function addRow() {
    if (!writable.value) return
    try {
        const row = draftEvent(form.value, view.value.roster, props.eventTypes, draft.value, editing.value)
        if (editing.value === null && draft.value.length >= 1000) throw new Error('Maximum 1000 events per submission.')
        if (editing.value === null) draft.value.push(row)
        else draft.value.splice(editing.value, 1, row)
        resetForm(); await nextTick(); playerInput.value?.focus()
    } catch (e) { formError.value = e.message }
}
function editRow(index) { editing.value = index; form.value = {...draft.value[index], minute: draft.value[index].minute ?? ''}; formError.value = ''; playerInput.value?.focus() }
function removeRow(index) { draft.value.splice(index, 1); resetForm() }
function choose(c) { resolution.value = {id: c.id, version: c.resolution_version, count: c.resolved_count ?? '', reason: ''}; error.value = '' }
async function write(path, payload, success) {
    busy.value = true; error.value = ''; notice.value = ''
    try {
        await axios.post(endpoint() + path, payload, http)
        notice.value = success
        await load()
    } catch (e) {
        error.value = requestError(e)
        if (e?.response?.status !== 422) refreshRequired.value = true
    } finally { busy.value = false }
}
function saveResolution() {
    const r = resolution.value
    if (!r || busy.value || refreshRequired.value || !Number.isInteger(r.count) || !r.reason.trim()) return
    return write('/conflicts/' + r.id, {expected_version:r.version, chosen_count:r.count, reason:r.reason.trim()}, 'Resolution recorded.')
}
async function confirmAction(kind) {
    decision.value = kind; await nextTick(); dialog.value?.showModal()
}
function cancelAction() { dialog.value?.close(); decision.value = null }
async function executeAction() {
    const kind = decision.value; cancelAction()
    if (kind === 'submit' && canSubmit.value) await write('/entry', {events: draft.value}, 'Your independent submission was recorded.')
    if (kind === 'finalize' && canFinalize.value) await write('/finalize', {}, 'Verified events finalized.')
}
</script>

<template>
<div class="match-desk">
    <header class="match-top"><Link href="/admin" class="match-brand">Nepal Fantasy <span>Staff</span></Link><div>{{ staff.name }} · {{ staff.role }} <button class="outline" @click="router.post('/logout')">Sign out</button></div></header>
    <main class="match-main">
        <Link href="/admin" class="match-back">← Football dashboard</Link>
        <h1>{{ operator ? 'Independent match entry' : 'Match verification' }}</h1>
        <p class="match-muted">Test-only workspace. Record and reconcile match facts; no fantasy points are calculated.</p>
        <section class="match-panel">
            <label for="fixture">Fixture (Nepal time)</label>
            <div class="match-inline"><select id="fixture" :value="selected ?? ''" :disabled="busy" @change="selectFixture">
                <option value="">Select a fixture</option><option v-for="f in fixtures" :key="f.id" :value="f.id">{{ f.home }} vs {{ f.away }} · {{ f.competition }} / {{ f.season }} / {{ f.gameweek }} · {{ f.kickoff_nepal }}</option>
            </select><button class="outline" :disabled="!selected || busy" @click="load">Refresh</button></div>
            <p v-if="!fixtures.length">No fixtures available.</p>
            <p v-if="fixture" class="match-muted">{{ fixture.home }} vs {{ fixture.away }} · {{ fixture.kickoff_nepal }} NPT</p>
        </section>
        <p v-if="busy" role="status">Working…</p><p v-if="notice" role="status" class="match-success">{{ notice }}</p>
        <p v-if="error" role="alert" class="match-error">{{ error }}</p>
        <p v-if="refreshRequired" class="match-muted">Refresh the selected fixture before retrying. Unsaved operator rows remain in this session.</p>
        <template v-if="view && operator">
            <section v-if="view.my_events !== null" class="match-panel"><h2>Your sealed submission</h2><p class="match-success">Recorded. You cannot edit this independent entry.</p><p v-if="!view.my_events.length">No events recorded.</p><ul v-else class="match-events"><li v-for="(e,i) in view.my_events" :key="i">{{ description(e) }}</li></ul></section>
            <template v-else>
                <section class="match-panel"><h2>{{ editing === null ? 'Add event' : 'Edit event' }}</h2><form class="match-form" @submit.prevent="addRow">
                    <label>Player<select ref="playerInput" v-model.number="form.player_id" :disabled="!writable"><option value="">Choose player</option><option v-for="p in view.roster" :key="p.id" :value="p.id">{{ p.name }} · {{ p.club_id === view.fixture.home_id ? fixture.home : fixture.away }} · {{ p.position }}</option></select></label>
                    <label>Event<select v-model="form.type" :disabled="!writable" @change="form.minute=''; form.value=''"><option v-for="t in eventTypes" :key="t" :value="t">{{ eventLabels[t] ?? t }}</option></select></label>
                    <label v-if="isTotal(form.type)">Total<input v-model.number="form.value" type="number" min="0" max="1000" step="1" :disabled="!writable"></label>
                    <label v-else>Match minute<input v-model.number="form.minute" type="number" min="0" max="300" step="1" :disabled="!writable"></label>
                    <button type="submit" class="primary" :disabled="!writable">{{ editing === null ? 'Add event' : 'Save row' }}</button><button type="button" class="outline" :disabled="busy" @click="resetForm">Clear</button>
                </form><p v-if="formError" role="alert" class="match-error">{{ formError }}</p><p class="match-muted">Repeat timed events as separate rows. Record each player total once, including zero when applicable.</p></section>
                <section class="match-panel"><h2>Draft submission · {{ draft.length }} events</h2><p v-if="!draft.length">No draft events yet.</p><ul class="match-events"><li v-for="(e,i) in draft" :key="i"><span>{{ description(e) }}</span><div class="match-inline"><button class="outline" :disabled="!writable || editing !== null" @click="editRow(i)">Edit</button><button class="outline" :disabled="!writable || editing !== null" @click="removeRow(i)">Remove</button></div></li></ul>
                    <p v-if="partial" class="match-muted">Add or clear the current row before submitting.</p><button class="primary" :disabled="!canSubmit" @click="confirmAction('submit')">Seal independent submission</button>
                </section>
            </template>
        </template>
        <template v-if="view && !operator">
            <section class="match-panel"><h2>Original submissions</h2><div class="match-originals"><article v-for="s in view.submissions" :key="s.entry_round"><h3>Entry {{ s.entry_round }}</h3><p class="match-muted">Staff #{{ s.entered_by }} · {{ nepalTime(s.submitted_at) }}</p><p v-if="!s.events.length">No events recorded.</p><ul class="match-events"><li v-for="(e,i) in s.events" :key="i">{{ description(e) }}</li></ul></article></div></section>
            <section class="match-panel"><h2>Conflicts · {{ view.conflicts.length }}</h2><p v-if="!view.conflicts.length">Both entries agree.</p>
                <article v-for="c in view.conflicts" :key="c.id" class="match-conflict"><h3>{{ description(c.event) }}</h3><p>Entry 1: {{ c.first_count }} · Entry 2: {{ c.second_count }} occurrences</p><p :class="c.resolved_count === null ? 'match-error' : 'match-success'">{{ c.resolved_count === null ? 'Unresolved' : 'Selected count: ' + c.resolved_count }}</p>
                    <details v-if="c.resolutions.length"><summary>Resolution audit</summary><p v-for="r in c.resolutions" :key="r.version">Version {{ r.version }} · count {{ r.chosen_count }} · staff #{{ r.resolved_by }} · {{ nepalTime(r.resolved_at) }} — {{ r.reason }}</p></details>
                    <form v-if="resolution?.id === c.id" class="match-resolve" @submit.prevent="saveResolution"><label>Choose submitted count<select v-model.number="resolution.count" :disabled="busy || refreshRequired"><option value="">Choose count</option><option :value="c.first_count">Entry 1 — {{ c.first_count }}</option><option :value="c.second_count">Entry 2 — {{ c.second_count }}</option></select></label><label>Reason<textarea v-model="resolution.reason" required maxlength="1000" :disabled="busy || refreshRequired"></textarea></label><div class="match-inline"><button class="primary" :disabled="busy || refreshRequired || resolution.count === '' || !resolution.reason.trim()">Record resolution</button><button type="button" class="outline" :disabled="busy" @click="resolution=null">Cancel</button></div></form>
                    <button v-else-if="!view.verified" class="outline" :disabled="busy || refreshRequired || !!resolution" @click="choose(c)">{{ c.resolved_count === null ? 'Resolve' : 'Revise decision' }}</button>
                </article>
            </section>
            <section class="match-panel"><h2>Verification</h2><template v-if="view.verified"><p class="match-success">Finalized by staff #{{ view.verified_by }}. Verified events are immutable.</p><p v-if="!view.verified_events.length">No verified events.</p><ul class="match-events"><li v-for="(row,i) in view.verified_events" :key="i">{{ description(row.event) }} · {{ row.occurrences }} occurrences</li></ul></template>
            <template v-else><p v-if="assessment.unresolved">{{ assessment.unresolved }} conflicts remain unresolved.</p><p v-if="assessment.contradictory" class="match-error">Select only one value for each player total before finalizing.</p><button class="primary" :disabled="!canFinalize" @click="confirmAction('finalize')">Finalize verified events</button></template></section>
        </template>
    </main>
    <dialog ref="dialog" class="match-dialog" aria-labelledby="confirm-heading" @cancel="decision=null"><h2 id="confirm-heading">{{ decision === 'submit' ? 'Seal submission?' : 'Finalize verified events?' }}</h2><p>{{ decision === 'submit' ? 'Record ' + draft.length + ' events. This submission is independent and cannot be edited after acceptance.' : 'Confirm the reconciled match facts. This cannot be undone. No points will be calculated.' }}</p><div class="match-inline"><button class="outline" autofocus @click="cancelAction">Cancel</button><button class="primary" @click="executeAction">Confirm</button></div></dialog>
</div>
</template>
