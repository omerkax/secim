export default function middleware(request) {
  const host = (request.headers.get("host") || "").toLowerCase();
  if (host.endsWith(".vercel.app")) {
    return new Response(
      `<!DOCTYPE html><html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Erişim kapalı</title></head><body style="font-family:system-ui,sans-serif;padding:2rem;text-align:center;color:#334155"><h1>Bu adres kullanılmıyor</h1><p>Seçim uygulamasına yalnızca resmi adres üzerinden erişilir.</p><p><a href="https://secim.omerkaya.com.tr">secim.omerkaya.com.tr</a></p></body></html>`,
      { status: 403, headers: { "Content-Type": "text/html; charset=utf-8" } }
    );
  }
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico).*)"],
};
