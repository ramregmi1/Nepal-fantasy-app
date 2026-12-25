<script setup>
import { ref, computed } from "vue";
import { router } from "@inertiajs/vue3";
import axios from "axios";
import {
    LayoutDashboard,
    Trophy,
    CalendarDays,
    Shield,
    Users,
    Flag,
    Timer,
    LogOut,
    Plus,
    Upload,
    Search,
    X,
    Pencil,
    ArrowRight,
    MountainSnow,
    Menu,
    Clock3,
    ChevronDown,
    ClipboardList,
} from "lucide-vue-next";
import sample from "./sample";
import "./dashboard.css";
const props = defineProps({ records: Object, staff: Object, demo: Boolean, eventWorkspace: Boolean });
const data = computed(() => (props.demo ? sample : props.records));
const admin = props.staff?.role === "admin";
const tabs = {
    overview: LayoutDashboard,
    competitions: Trophy,
    seasons: Flag,
    clubs: Shield,
    players: Users,
    gameweeks: Timer,
    fixtures: CalendarDays,
};
const fields = {
    competitions: ["name"],
    seasons: ["competition_id", "name"],
    clubs: ["name", "source_id"],
    players: ["name", "source_id", "club_id", "position", "price", "status"],
    gameweeks: ["name", "deadline"],
    fixtures: ["gameweek_id", "home_id", "away_id", "kickoff"],
};
const titles = {
    competition_id: "Competition",
    club_id: "Club",
    gameweek_id: "Gameweek",
    home_id: "Home club",
    away_id: "Away club",
    source_id: "Source ID",
    deadline: "Deadline · Nepal time",
    kickoff: "Kickoff · Nepal time",
};
const related = {
    competition_id: "competitions",
    club_id: "clubs",
    home_id: "clubs",
    away_id: "clubs",
    gameweek_id: "gameweeks",
};
const tab = ref("overview"),
    season = ref(data.value.seasons.at(-1)?.id),
    query = ref(""),
    drawer = ref(false),
    dialog = ref(),
    kind = ref(""),
    form = ref({}),
    busy = ref(false),
    errors = ref([]),
    preview = ref(),
    file = ref(),
    toast = ref("");
function go(t) {
    tab.value = t;
    query.value = "";
    drawer.value = false;
}
function list(t) {
    return data.value[t].filter(
        (r) => !r.season_id || r.season_id === season.value,
    );
}
function name(t, id) {
    return data.value[t].find((r) => r.id === id)?.name;
}
const seasonTitle = (r) =>
    name("competitions", r.competition_id) + " · " + r.name;
const games = computed(() =>
    list("fixtures").sort((a, b) => a.kickoff.localeCompare(b.kickoff)),
);
const now = () => new Date(Date.now() + 20700000).toISOString().slice(0, 16);
const upcoming = computed(() => games.value.filter((g) => g.kickoff >= now()));
const next = computed(
    () =>
        list("gameweeks")
            .filter((g) => g.deadline >= now())
            .sort((a, b) => a.deadline.localeCompare(b.deadline))[0],
);
function date(s) {
    return (
        new Date(s + "Z").toLocaleDateString("en-GB", {
            day: "numeric",
            month: "short",
            year: "numeric",
            timeZone: "UTC",
        }) +
        " · " +
        s.slice(11)
    );
}
function display(r, f) {
    return related[f]
        ? name(related[f], r[f])
        : ["deadline", "kickoff"].includes(f)
          ? date(r[f])
          : r[f];
}
const rows = computed(() =>
    (tab.value === "fixtures" ? games.value : list(tab.value)).filter((r) =>
        fields[tab.value].some((f) =>
            String(display(r, f))
                .toLowerCase()
                .includes(query.value.toLowerCase()),
        ),
    ),
);
const options = (f) =>
    related[f]
        ? list(related[f])
        : {
              position: ["GK", "DEF", "MID", "FWD"],
              status: ["active", "injured"],
          }[f]?.map((name) => ({ id: name, name }));
const action = computed(() =>
    !list("competitions").length
        ? "competitions"
        : !season.value
          ? "seasons"
          : !list("clubs").length
            ? "clubs"
            : !list("gameweeks").length
              ? "gameweeks"
              : "fixtures",
);
const singular = (t) => t.slice(0, -1);
function open(t, r = {}) {
    kind.value = t;
    form.value = {
        competition_id: list("competitions")[0]?.id,
        status: "active",
        ...r,
    };
    errors.value = [];
    file.value = null;
    preview.value = null;
    dialog.value.showModal();
}
async function submit() {
    busy.value = true;
    errors.value = [];
    try {
        const t = kind.value;
        let url = "/admin/" + t + (form.value.id ? "/" + form.value.id : "");
        let body = { ...form.value, season_id: season.value };
        if (t === "roster") {
            body = new FormData();
            body.append("file", file.value);
            body.append("season_id", season.value);
            body.append("confirm", preview.value ? "1" : "0");
        }
        const res = await axios.post(url, body);
        if (t === "roster" && !preview.value) {
            preview.value = res.data;
            return;
        }
        router.reload({
            only: ["records"],
            onSuccess: () => {
                if (t === "seasons") season.value = res.data.id;
                dialog.value.close();
                toast.value =
                    t === "roster" ? "Roster imported" : "Changes saved";
                setTimeout(() => (toast.value = ""), 3000);
            },
        });
    } catch (e) {
        errors.value = Object.values(
            e.response?.data?.errors ?? {
                error: "Unable to save. Reload and try again.",
            },
        ).flat();
    } finally {
        busy.value = false;
    }
}
const colors = [
    "#166250",
    "#317ab1",
    "#bd4739",
    "#8961af",
    "#cb7928",
    "#3d4d93",
    "#237b87",
    "#b84477",
];
</script>
<template>
    <div class="desk">
        <aside :class="{ expanded: drawer }">
            <strong class="brand"
                ><MountainSnow :size="30" /> Nepal Fantasy</strong
            >
            <nav>
                <button
                    v-for="(icon, t) in tabs"
                    :key="t"
                    :class="{ selected: tab === t }"
                    @click="go(t)"
                >
                    <component :is="icon" />{{ t }}
                </button>
                <a v-if="eventWorkspace && !demo" class="event-nav-link" href="/admin/match-events">
                    <ClipboardList /> Match events
                </a>
            </nav>
            <div class="account">
                <b>{{ staff?.name || "Sample workspace" }}</b
                ><small>{{ staff?.role || "Read-only demo" }}</small>
                <a v-if="admin" href="/horizon">Queue dashboard ↗</a>
                <button v-if="!demo" @click="router.post('/logout')">
                    <LogOut /> Sign out</button
                ><a v-else href="/">Staff sign-in →</a>
            </div>
        </aside>
        <section class="workspace">
            <header>
                <button
                    class="mobile"
                    aria-label="Menu"
                    @click="drawer = !drawer"
                >
                    <Menu />
                </button>
                <label class="season"
                    ><Trophy /><select aria-label="Season" v-model="season">
                        <option v-if="!season" disabled :value="undefined">
                            No season yet
                        </option>
                        <option v-for="r in list('seasons')" :value="r.id">
                            {{ seasonTitle(r) }}
                        </option></select
                    ><ChevronDown
                /></label>
                <span class="zone"><Clock3 /> Nepal time · UTC+5:45</span
                ><b v-if="demo" class="badge">Sample data</b>
            </header>
            <main>
                <div class="heading">
                    <h1>
                        {{ tab === "overview" ? "Football overview" : tab }}
                    </h1>
                    <template v-if="admin">
                        <button
                            v-if="
                                season &&
                                ['players', 'clubs', 'overview'].includes(tab)
                            "
                            class="outline"
                            @click="open('roster')"
                        >
                            <Upload />Import CSV
                        </button>
                        <button
                            class="primary"
                            @click="
                                open(
                                    tab === 'overview' ||
                                        (!season &&
                                            tab !== 'competitions' &&
                                            !(
                                                tab === 'seasons' &&
                                                list('competitions').length
                                            ))
                                        ? action
                                        : tab,
                                )
                            "
                        >
                            <Plus />Add
                            {{
                                singular(
                                    tab === "overview" ||
                                        (!season &&
                                            tab !== "competitions" &&
                                            !(
                                                tab === "seasons" &&
                                                list("competitions").length
                                            ))
                                        ? action
                                        : tab,
                                )
                            }}
                        </button>
                    </template>
                </div>
                <template v-if="tab === 'overview'">
                    <div class="metrics">
                        <button
                            v-for="t in [
                                'clubs',
                                'players',
                                'gameweeks',
                                'fixtures',
                            ]"
                            @click="go(t)"
                        >
                            <component :is="tabs[t]" /><span>{{ t }}</span
                            ><strong>{{ list(t).length }}</strong>
                        </button>
                    </div>
                    <div class="columns">
                        <section class="panel">
                            <div class="bar">
                                <h2>Upcoming fixtures</h2>
                                <button @click="go('fixtures')">
                                    View all <ArrowRight />
                                </button>
                            </div>
                            <div class="game" v-for="r in upcoming.slice(0, 5)">
                                <div>
                                    <b>{{ date(r.kickoff).split(" · ")[0] }}</b
                                    ><small
                                        >{{ r.kickoff.slice(11) }} NPT</small
                                    >
                                </div>
                                <span v-for="id in [r.home_id, r.away_id]"
                                    ><Shield
                                        :fill="colors[id % 8]"
                                        :color="colors[id % 8]"
                                    />{{ name("clubs", id) }}</span
                                >
                            </div>
                            <p v-if="!upcoming.length" class="empty">
                                No upcoming fixtures. Add two clubs and a
                                gameweek to schedule a match.
                            </p>
                        </section>
                        <div>
                            <section class="pitch">
                                <small>NEXT DEADLINE</small>
                                <h2>
                                    {{ next?.name || "No upcoming deadline" }}
                                </h2>
                                <p>
                                    {{
                                        next
                                            ? date(next.deadline) + " NPT"
                                            : "Set a deadline in Gameweeks."
                                    }}
                                </p>
                                <svg viewBox="0 0 320 100" aria-hidden="true">
                                    <circle
                                        cx="248"
                                        cy="34"
                                        r="24"
                                        fill="#e0fa83"
                                    />
                                    <path
                                        d="M0 80L85 26 136 66 191 3 277 77 320 42V100H0"
                                        fill="#529474"
                                    />
                                    <path
                                        d="M156 43L191 3 230 37 202 25 194 36 183 24Z"
                                        fill="#f1ffe1"
                                    />
                                    <path
                                        d="M0 48L160 93 320 50V100H0"
                                        fill="#22735b"
                                    />
                                </svg>
                            </section>
                            <section class="panel roster">
                                <div class="bar">
                                    <h2>Player availability</h2>
                                    <button
                                        @click="go('players')"
                                        aria-label="Players"
                                    >
                                        <ArrowRight />
                                    </button>
                                </div>
                                <p v-for="s in ['active', 'injured']">
                                    <i :class="s"></i>{{ s
                                    }}<b>{{
                                        list("players").filter(
                                            (p) => p.status === s,
                                        ).length
                                    }}</b>
                                </p>
                            </section>
                        </div>
                    </div>
                </template>
                <section class="panel" v-else>
                    <label class="find"
                        ><Search /><input
                            v-model="query"
                            :placeholder="'Search ' + tab"
                    /></label>
                    <div class="scroll">
                        <table>
                            <thead>
                                <tr>
                                    <th v-for="f in fields[tab]">
                                        {{ titles[f] || f }}
                                    </th>
                                    <th v-if="admin">Edit</th>
                                </tr>
                            </thead>
                            <tbody>
                                <tr v-for="r in rows" :key="r.id">
                                    <td v-for="f in fields[tab]">
                                        {{ display(r, f) }}
                                    </td>
                                    <td v-if="admin">
                                        <button
                                            aria-label="Edit"
                                            @click="open(tab, r)"
                                        >
                                            <Pencil />
                                        </button>
                                    </td>
                                </tr>
                            </tbody>
                        </table>
                    </div>
                    <p class="empty" v-if="!rows.length">
                        {{
                            query
                                ? "No matching records."
                                : "No " + tab + " yet."
                        }}
                    </p>
                </section>
                <p class="notice" v-if="toast" role="status">{{ toast }}</p>
            </main>
        </section>
        <dialog ref="dialog">
            <form @submit.prevent="submit">
                <div class="bar">
                    <h2>
                        {{
                            kind === "roster"
                                ? "Import roster"
                                : (form.id ? "Edit " : "Add ") + singular(kind)
                        }}
                    </h2>
                    <button
                        type="button"
                        aria-label="Close"
                        @click="dialog.close()"
                    >
                        <X />
                    </button>
                </div>
                <template v-if="kind === 'roster'">
                    <a href="/roster.csv" download>Download sample CSV ↓</a>
                    <input
                        required
                        type="file"
                        accept=".csv"
                        @change="
                            file = $event.target.files[0];
                            preview = null;
                        "
                    />
                    <template v-if="preview"
                        ><p>
                            {{ preview.clubs }} clubs ·
                            {{ preview.players }} players. Matching IDs update
                            existing players.
                        </p>
                        <div class="scroll">
                            <table>
                                <tr v-for="r in preview.rows">
                                    <td v-for="v in r">{{ v }}</td>
                                </tr>
                            </table>
                        </div></template
                    >
                </template>
                <label v-else v-for="f in fields[kind]"
                    >{{ titles[f] || f }}
                    <select
                        v-if="options(f)"
                        required
                        v-model="form[f]"
                        :disabled="!!form.id && f === 'competition_id'"
                    >
                        <option v-for="o in options(f)" :value="o.id">
                            {{ o.name }}
                        </option>
                    </select>
                    <input
                        v-else
                        v-model="form[f]"
                        required
                        :disabled="!!form.id && f === 'source_id'"
                        :type="
                            ['deadline', 'kickoff'].includes(f)
                                ? 'datetime-local'
                                : f === 'price'
                                  ? 'number'
                                  : 'text'
                        "
                        :step="f === 'price' ? 0.01 : undefined"
                    />
                    <small v-if="options(f)?.length === 0"
                        >Add {{ related[f] }} first.</small
                    ></label
                >
                <p v-for="e in errors" role="alert">{{ e }}</p>
                <button class="primary" :disabled="busy">
                    {{
                        kind === "roster"
                            ? preview
                                ? "Confirm import"
                                : "Preview CSV"
                            : "Save"
                    }}
                </button>
            </form>
        </dialog>
    </div>
</template>
