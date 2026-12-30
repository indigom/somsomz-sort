import { playerCode, readJson, route } from "../server/http.js";
import { submitRecords } from "../server/players.js";

export const POST = route(async (request) => submitRecords(playerCode(request), await readJson(request)));
