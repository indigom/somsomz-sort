import { playerCode, route } from "../server/http.js";
import { readMe } from "../server/players.js";

export const GET = route((request) => readMe(playerCode(request)));
