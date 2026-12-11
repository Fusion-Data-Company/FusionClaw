import { readFileSync } from "node:fs";
import { join } from "node:path";

// Served by the app so the one-line install always matches this deployment.
// Read at build time (force-static), so the file ships as a static asset.
// text/plain so a click in a browser shows the script instead of downloading it.
export const dynamic = "force-static";

export function GET() {
  const body = readFileSync(join(process.cwd(), "installer", "install.sh"), "utf8");
  return new Response(body, {
    headers: {
      "Content-Type": "text/plain; charset=utf-8",
      "Cache-Control": "public, max-age=300, s-maxage=300",
      "X-Content-Type-Options": "nosniff",
    },
  });
}
