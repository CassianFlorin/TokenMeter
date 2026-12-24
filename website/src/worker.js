const REPO = "CassianFlorin/TokenMeter";
const RELEASES_PAGE = `https://github.com/${REPO}/releases/latest`;
const LATEST_API = `https://api.github.com/repos/${REPO}/releases/latest`;

async function getLatestRelease() {
  const res = await fetch(LATEST_API, {
    headers: {
      "User-Agent": "TokenMeter-Website/1.0",
      Accept: "application/vnd.github+json",
    },
    cf: {
      cacheTtl: 300,
      cacheEverything: true,
    },
  });
  if (!res.ok) {
    throw new Error(`GitHub API ${res.status}`);
  }
  const data = await res.json();
  const assets = Array.isArray(data.assets) ? data.assets : [];
  const dmg = assets.find((a) => typeof a.name === "string" && a.name.endsWith(".dmg"));
  return {
    tag: data.tag_name || "latest",
    version: (data.tag_name || "").replace(/^v/, ""),
    releaseUrl: data.html_url || RELEASES_PAGE,
    dmgName: dmg?.name || "TokenMeter.dmg",
    dmgUrl: dmg?.browser_download_url || null,
    dmgSize: dmg?.size || null,
  };
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    // Lightweight JSON endpoint so the landing page displays the live latest version
    if (url.pathname === "/api/latest") {
      try {
        const latest = await getLatestRelease();
        return new Response(JSON.stringify(latest), {
          headers: {
            "Content-Type": "application/json; charset=utf-8",
            "Cache-Control": "public, max-age=300",
          },
        });
      } catch (err) {
        return new Response(
          JSON.stringify({ error: String(err), releaseUrl: RELEASES_PAGE }),
          {
            status: 502,
            headers: { "Content-Type": "application/json; charset=utf-8" },
          }
        );
      }
    }

    // Direct 1-click DMG download streamed through Cloudflare Edge (no GitHub page jump)
    if (url.pathname === "/download" || url.pathname === "/download/") {
      try {
        const latest = await getLatestRelease();
        if (!latest.dmgUrl) {
          return Response.redirect(latest.releaseUrl, 302);
        }

        const upstream = await fetch(latest.dmgUrl, {
          headers: { "User-Agent": "TokenMeter-Website/1.0" },
          redirect: "follow",
          cf: {
            cacheTtl: 3600,
            cacheEverything: true,
          },
        });

        if (!upstream.ok || !upstream.body) {
          return Response.redirect(latest.dmgUrl, 302);
        }

        const headers = new Headers();
        headers.set("Content-Type", "application/x-apple-diskimage");
        headers.set("Content-Disposition", `attachment; filename="${latest.dmgName}"`);
        headers.set("Cache-Control", "public, max-age=300");
        headers.set("X-TokenMeter-Version", latest.tag);
        const contentLength = upstream.headers.get("Content-Length");
        if (contentLength) {
          headers.set("Content-Length", contentLength);
        }

        return new Response(upstream.body, {
          status: 200,
          headers,
        });
      } catch {
        return Response.redirect(RELEASES_PAGE, 302);
      }
    }

    return env.ASSETS.fetch(request);
  },
};
