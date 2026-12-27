import { route } from "../server/http.js";
import { readRanking } from "../server/players.js";

export const GET = route(async () => ({ players: await readRanking() }));
