import { readFileSync } from "node:fs";
import { join } from "node:path";

// Served by the app so the one-line install always matches this deployment.
// Read at build time (force-static), so the file ships as a static asset.
export const dynamic = "force-static";

export function GET() {
  const body = readFileSync(join(process.cwd(), "installer", "agent.md"), "utf8");
  return new Response(body, {
    headers: {
      "Content-Type": "text/markdown; charset=utf-8",
      "Cache-Control": "public, max-age=300, s-maxage=300",
      "X-Content-Type-Options": "nosniff",
    },
  });
}
