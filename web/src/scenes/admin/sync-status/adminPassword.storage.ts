// The admin password is kept for the browser session only (sessionStorage): closing the tab forgets it.
// Storage can be unavailable (private browsing, blocked site data): the page then asks again each time.
const STORAGE_KEY = 'plaid.adminPassword';

export function readAdminPassword(): string | null {
  try {
    return sessionStorage.getItem(STORAGE_KEY);
  } catch {
    return null;
  }
}

export function storeAdminPassword(password: string) {
  try {
    sessionStorage.setItem(STORAGE_KEY, password);
  } catch {
    // Kept in memory only.
  }
}

export function forgetAdminPassword() {
  try {
    sessionStorage.removeItem(STORAGE_KEY);
  } catch {
    // Nothing was stored.
  }
}
