import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";

export type Announcement = { id: string; title: string; body: string; date: string };

export type LandingContent = {
  headline: string; subtitle: string; bullets: string[]; photo_url: string; cta_heading: string;
  school_name: string; logo_url: string; brand_color: string;
  welcome_title: string; welcome_text: string;
  announcements: Announcement[];
  show_prices: boolean; prices_heading: string;
};

export const defaultLanding: LandingContent = {
  headline: "1-on-1 private online English lessons",
  subtitle: "Speak English with confidence. Personal lessons, your own curriculum, and clear progress tracking — all in one student portal.",
  bullets: ["Lessons for kids, teens and adults", "Learn at your own pace", "See every lesson and score"],
  photo_url: "",
  cta_heading: "Ready to speak English with confidence?",
  school_name: "ARP Speak English With Me",
  logo_url: "",
  brand_color: "",
  welcome_title: "",
  welcome_text: "",
  announcements: [],
  show_prices: true,
  prices_heading: "Lesson prices & packages",
};

let cache: LandingContent | null = null;
let cacheSessionId: string | null | undefined;
let pending: Promise<LandingContent> | null = null;
let pendingSessionId: string | null | undefined;
let activeSessionId: string | null | undefined;
let loadVersion = 0;
let authListenerInstalled = false;
const listeners = new Set<(c: LandingContent) => void>();

function changeSessionScope(sessionId: string | null) {
  if (activeSessionId === sessionId) return false;
  activeSessionId = sessionId;
  loadVersion += 1;
  cache = null;
  cacheSessionId = undefined;
  pending = null;
  pendingSessionId = undefined;
  listeners.forEach((listener) => listener(defaultLanding));
  return true;
}

function installAuthListener() {
  if (authListenerInstalled) return;
  authListenerInstalled = true;
  supabase.auth.onAuthStateChange((_event, session) => {
    if (changeSessionScope(session?.user.id ?? null)) {
      window.setTimeout(() => { void load(); }, 0);
    }
  });
}

async function load() {
  const { data: { session } } = await supabase.auth.getSession();
  const sessionId = session?.user.id ?? null;
  changeSessionScope(sessionId);

  if (cache && cacheSessionId === sessionId) return cache;
  if (pending && pendingSessionId === sessionId) return pending;

  const version = loadVersion;
  const request = (async () => {
    let content: unknown;
    if (sessionId) {
      const { data } = await supabase.from("landing_content").select("content").eq("id", 1).maybeSingle();
      content = data?.content;
    } else {
      const { data } = await supabase.rpc("get_public_landing_content");
      content = data;
    }

    if (version !== loadVersion || activeSessionId !== sessionId) return cache ?? defaultLanding;

    cache = { ...defaultLanding, ...((content as Partial<LandingContent> | null) ?? {}) };
    cacheSessionId = sessionId;
    listeners.forEach((listener) => listener(cache!));
    return cache;
  })();

  pending = request;
  pendingSessionId = sessionId;
  request.then(
    () => { if (pending === request) { pending = null; pendingSessionId = undefined; } },
    () => { if (pending === request) { pending = null; pendingSessionId = undefined; } },
  );
  return request;
}

/** Call after saving so every open page picks up the new content. */
export function publishLanding(c: LandingContent) {
  cache = c;
  cacheSessionId = activeSessionId;
  listeners.forEach((l) => l(c));
}

export function useSiteContent() {
  const [c, setC] = useState<LandingContent>(cache ?? defaultLanding);
  useEffect(() => {
    installAuthListener();
    listeners.add(setC);
    void load();
    return () => { listeners.delete(setC); };
  }, []);
  return c;
}

/** Editable local copy for the admin editor. */
export function useLandingContent() {
  const shared = useSiteContent();
  const [c, setC] = useState<LandingContent>(shared);
  const [touched, setTouched] = useState(false);
  useEffect(() => { if (!touched) setC(shared); }, [shared, touched]);
  return [c, (v: LandingContent) => { setTouched(true); setC(v); }] as const;
}

/** "#0E3181" -> "222 80% 28%" */
export function hexToHsl(hex: string): string | null {
  const m = /^#?([0-9a-f]{6})$/i.exec(hex.trim());
  if (!m) return null;
  const n = parseInt(m[1], 16);
  const r = ((n >> 16) & 255) / 255, g = ((n >> 8) & 255) / 255, b = (n & 255) / 255;
  const max = Math.max(r, g, b), min = Math.min(r, g, b);
  const l = (max + min) / 2;
  let h = 0, s = 0;
  if (max !== min) {
    const d = max - min;
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    h = max === r ? (g - b) / d + (g < b ? 6 : 0) : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
    h *= 60;
  }
  return `${Math.round(h)} ${Math.round(s * 100)}% ${Math.round(l * 100)}%`;
}
