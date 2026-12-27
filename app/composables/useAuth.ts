import type { User } from '@supabase/supabase-js';
import type { Profile } from '~/types';

const initTasks = new WeakMap<object, Promise<void>>();
const subscribedClients = new WeakSet<object>();

export function useAuth() {
  const supabase = useSupabase();
  const user = useState<User | null>('auth-user', () => null);
  const profile = useState<Profile | null>('auth-profile', () => null);
  const loading = useState<boolean>('auth-loading', () => true);
  const authError = useState<string | null>('auth-error', () => null);
  const authenticating = useState<boolean>('authenticating', () => false);
  const profileRequest = useState<number>('auth-profile-request', () => 0);

  async function loadProfile(userId: string) {
    const request = ++profileRequest.value;
    const { data, error } = await supabase
      .from('profiles')
      .select('*')
      .eq('id', userId)
      .maybeSingle();

    // Ignore an older lookup if the session changed while it was in flight.
    if (request !== profileRequest.value || user.value?.id !== userId) return null;
    if (error) {
      profile.value = null;
      authError.value = 'Could not load your account profile. Please try again.';
      return null;
    }

    profile.value = data as Profile | null;
    authError.value = null;
    return profile.value;
  }

  function clearAuthState() {
    ++profileRequest.value;
    user.value = null;
    profile.value = null;
  }

  async function discardInvalidSession() {
    clearAuthState();
    // Local sign-out avoids revoking other active sessions on a shared account.
    await supabase.auth.signOut({ scope: 'local' });
  }

  async function acceptSession(nextUser: User | null) {
    user.value = nextUser;
    if (!nextUser) {
      clearAuthState();
      authError.value = null;
      return;
    }

    const nextProfile = await loadProfile(nextUser.id);
    if (user.value?.id !== nextUser.id) return;
    if (!nextProfile || nextProfile.status !== 'active') {
      await discardInvalidSession();
    }
  }

  async function init() {
    const existingTask = initTasks.get(supabase);
    if (existingTask) return existingTask;

    const task = (async () => {
      try {
        if (!subscribedClients.has(supabase)) {
          subscribedClients.add(supabase);
          supabase.auth.onAuthStateChange((_event, session) => {
            // Defer Supabase queries until the auth callback releases its lock.
            if (loading.value || authenticating.value) return;
            Promise.resolve().then(() => acceptSession(session?.user ?? null));
          });
        }

        const { data, error } = await supabase.auth.getSession();
        if (error) throw error;
        await acceptSession(data.session?.user ?? null);
      } catch (error) {
        clearAuthState();
        authError.value = error instanceof Error
          ? error.message
          : 'Could not restore your sign-in session.';
      } finally {
        loading.value = false;
      }
    })();

    initTasks.set(supabase, task);
    return task;
  }

  async function signIn(email: string, password: string) {
    authError.value = null;
    authenticating.value = true;
    try {
      const { data, error } = await supabase.auth.signInWithPassword({
        email: email.normalize('NFKC').trim().toLowerCase(),
        password,
      });
      if (error) {
        throw new Error(error.status === 400 || error.status === 401
          ? 'Email or password is incorrect.'
          : 'Sign-in is temporarily unavailable. Please try again.');
      }
      if (!data.user) throw new Error('Sign-in did not return an account. Please try again.');

      user.value = data.user;
      const signedInProfile = await loadProfile(data.user.id);
      if (!signedInProfile || signedInProfile.status !== 'active') {
        const message = signedInProfile
          ? 'This account is inactive. Contact an administrator.'
          : authError.value ?? 'This account does not have an Ajo profile. Contact an administrator.';
        await discardInvalidSession();
        throw new Error(message);
      }

      return signedInProfile;
    } finally {
      authenticating.value = false;
    }
  }

  async function signOut() {
    try {
      const { error } = await supabase.auth.signOut();
      if (error) throw error;
    } finally {
      clearAuthState();
      await navigateTo('/login');
    }
  }

  return { user, profile, loading, authError, init, signIn, signOut };
}
