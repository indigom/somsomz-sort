import { readJson, route } from "../server/http.js";
import { registerPlayer } from "../server/players.js";

export const POST = route(async (request) => registerPlayer((await readJson(request))?.nickname));
