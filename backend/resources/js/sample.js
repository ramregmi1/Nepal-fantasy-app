const clubs = [
    "Kathmandu Peaks",
    "Pokhara Lakes",
    "Lalitpur City",
    "Biratnagar FC",
    "Chitwan Tigers",
    "Dharan United",
    "Butwal Rovers",
    "Janakpur FC",
].map((name, i) => ({
    id: i + 1,
    name,
    season_id: 1,
    source_id: "C0" + (i + 1),
}));
const day = (offset, time) =>
    new Date(Date.now() + offset * 86400000).toISOString().slice(0, 10) +
    "T" +
    time;
const gameweeks = Array.from({ length: 4 }, (_, i) => ({
    id: i + 1,
    season_id: 1,
    name: "Gameweek " + (i + 1),
    deadline: day(i * 7 + 1, "13:00"),
}));
const fixtures = gameweeks.flatMap((g, i) =>
    [0, 1, 2, 3].map((n) => ({
        id: i * 4 + n + 1,
        season_id: 1,
        gameweek_id: g.id,
        home_id: n + 1,
        away_id: 5 + ((n + i) % 4),
        kickoff: day(1 + i * 7 + Math.floor(n / 2), n % 2 ? "17:30" : "14:00"),
    })),
);
const players = Array.from({ length: 88 }, (_, i) => ({
    id: i + 1,
    source_id: "P" + (i + 1),
    season_id: 1,
    club_id: (i % 8) + 1,
    name:
        [
            "Suman",
            "Rohan",
            "Prakash",
            "Aayush",
            "Manish",
            "Ajay",
            "Kiran",
            "Nabin",
            "Sagar",
            "Bibek",
            "Aarav",
        ][Math.floor(i / 8)] +
        " " +
        [
            "Thapa",
            "Rai",
            "Shrestha",
            "Tamang",
            "Gurung",
            "Lama",
            "Shah",
            "Karki",
        ][i % 8],
    position: [
        "GK",
        "DEF",
        "DEF",
        "DEF",
        "DEF",
        "MID",
        "MID",
        "MID",
        "MID",
        "FWD",
        "FWD",
    ][Math.floor(i / 8)],
    price: 5 + (i % 5),
    status: i % 19 ? "active" : "injured",
}));
export default {
    competitions: [{ id: 1, name: "Nepal Premier Division" }],
    seasons: [{ id: 1, competition_id: 1, name: "2026/27" }],
    clubs,
    players,
    gameweeks,
    fixtures,
};
