import { UserAgent } from "./useragents.js";

// Inject CLI flags from environment variables
if (process.env["APPEND_ASTERISK"] === "true") {
  process.argv.push("--appendAsterisk");
}

if (process.env["MEDIA_PORTAL"] === "true") {
  process.argv.push("--mediaportal");
}

const validCountries = [
  "ABW", "AIA", "ARG", "ATG", "BHS", "BLZ", "BRA", "BRB", "BMU", "CAN", "COL", "CRI",
  "CUW", "CYM", "DMA", "DOM", "ECU", "GRD", "GTM", "GUY", "HND", "JAM", "KNA", "LCA",
  "MAF", "MEX", "PAN", "PER", "TCA", "TTO", "URY", "USA", "VCT", "VEN", "VGB"
];

/** Read "--name=value" or "--name value" from the command line. */
export function getOption(name: string): string | undefined {
  const flag = `--${name}`;
  for (const [i, arg] of process.argv.entries()) {
    if (arg === flag) return process.argv[i + 1];
    if (arg.startsWith(`${flag}=`)) return arg.slice(flag.length + 1);
  }
  return undefined;
}

const MAX_TIMESPAN_HOURS = 360;

/**
 * Validate the requested timespan. An invalid value used to produce zero
 * requests (overwriting the guide with an empty file) and a huge one an
 * unbounded number of concurrent requests.
 */
export function parseTimespan(value: string): number {
  const hours = /^\d+$/.test(value.trim()) ? Number(value) : NaN;
  if (!(hours >= 1 && hours <= MAX_TIMESPAN_HOURS)) {
    throw new Error(
      `Invalid timespan: "${value}" (expected 1-${MAX_TIMESPAN_HOURS} hours)`,
    );
  }
  return hours;
}

export function processLineupId(): string {
  const country =
    process.env["COUNTRY"] ||
    getOption("country") ||
    "USA";

  const lineupId =
    process.env["LINEUP_ID"] ||
    getOption("lineupId") ||
    `${country}-lineupId-DEFAULT`;

  if (!validCountries.includes(country)) {
    throw new Error(`Invalid country code: ${country}`);
  }

  if (lineupId.includes("OTA")) {
    return `${country}-lineupId-DEFAULT`;
  }

  return lineupId;
}

export function getHeadendId(lineupId: string): string {
  if (lineupId.includes("OTA")) {
    return "lineupId";
  }

  const match = lineupId.match(/^(?:[A-Z]{3})-(.*?)(?:-[A-Z]+)?$/);

  return match?.[1] || "lineup";
}

export function getConfig() {
  const lineupId = processLineupId();
  const headendId = getHeadendId(lineupId);

  const country =
    process.env["COUNTRY"] ||
    getOption("country") ||
    "USA";

  if (!validCountries.includes(country)) {
    throw new Error(`Invalid country code: ${country}`);
  }

  return {
    baseUrl: "https://tvlistings.gracenote.com/api/grid",
    lineupId,
    headendId,
    timespan: parseTimespan(
      process.env["TIMESPAN"] ||
        getOption("timespan") ||
        "72",
    ),
    country,
    postalCode:
      process.env["POSTAL_CODE"] ||
      getOption("postalCode") ||
      "-",
    pref:
      process.env["PREF"] ||
      getOption("pref") ||
      "",
    timezone: process.env["TZ"] || "America/New_York",
    userAgent:
      process.env["USER_AGENT"] ||
      getOption("userAgent") ||
      UserAgent,
    outputFile:
      process.env["OUTPUT_FILE"] ||
      getOption("outputFile") ||
      "xmltv.xml",
  };
}
