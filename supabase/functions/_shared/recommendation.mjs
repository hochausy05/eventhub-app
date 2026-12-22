// Validate model output against the server-supplied published catalogue.
export function selectRecommendations(value, allowedIds) {
  if (!value || !Array.isArray(value.recommendations)) return [];
  const allowed = new Set(allowedIds);
  const seen = new Set();
  const result = [];
  for (const item of value.recommendations) {
    if (!item || typeof item.id !== 'string' || !allowed.has(item.id) || seen.has(item.id)) continue;
    if (typeof item.reason !== 'string' || !item.reason.trim()) continue;
    seen.add(item.id);
    result.push({id: item.id, reason: item.reason.trim().slice(0, 240)});
    if (result.length === 3) break;
  }
  return result;
}

export function validPreferences(value) {
  return typeof value === 'string' && value.trim().length >= 3 && value.trim().length <= 500;
}
