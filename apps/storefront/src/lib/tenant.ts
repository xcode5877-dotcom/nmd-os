import { resolveTenantFromUrl, setLastTenant, parseSubdomainTenant } from '@nmd/core';

const LEGACY_PATH_PREFIXES = ['p', 'c', 'cart', 'checkout', 'order'];

/** Subdomains that are NOT store tenants (reserved for other apps or apex) */
const RESERVED_SUBDOMAINS = ['www', 'api', 'admin', 'mall', 'superadmin', 'courier', 'nmd'];

/** Extract tenant slug from subdomain. e.g. buffalo28.nmd.marketing -> buffalo28 */
export function getTenantSlugFromHostname(hostname: string): string | null {
  if (hostname === 'nmd.marketing' || hostname === 'www.nmd.marketing') return null;
  const sub = parseSubdomainTenant(hostname);
  if (!sub || RESERVED_SUBDOMAINS.includes(sub.toLowerCase())) return null;
  return sub;
}

/** Extract tenant slug from path when using /:tenantSlug/... routes */
export function getTenantSlugFromPath(pathname: string): string | null {
  const segments = pathname.split('/').filter(Boolean);
  const first = segments[0];
  if (!first) return null;
  if (LEGACY_PATH_PREFIXES.includes(first)) return null;
  return first;
}

/** Resolve tenant: path param, then subdomain, then ?tenant=, then localStorage */
export function getTenantSlugOrId(): string | null {
  if (typeof window === 'undefined') return null;
  const fromPath = getTenantSlugFromPath(window.location.pathname);
  if (fromPath) return fromPath;
  const fromSubdomain = getTenantSlugFromHostname(window.location.hostname);
  if (fromSubdomain) return fromSubdomain;
  return resolveTenantFromUrl();
}

export function persistTenant(slugOrId: string): void {
  setLastTenant(slugOrId);
}
