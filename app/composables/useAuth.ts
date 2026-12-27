import type { Profile } from '~/types';

export function useAuth() {
  const supabase = useSupabase();
  const user = useState<any>('auth-user', () => null);
  const profile = useState<Profile | null>('auth-profile', () => null);
  const loading = useState<boolean>('auth-loading', () => true);

  async function loadProfile(userId: string) {
    const { data, error } = await supabase
      .from('profiles')
      .select('*')
      .eq('id', userId)
      .maybeSingle();
    if (error) {
      profile.value = null;
      return null;
    }
    profile.value = data as Profile;
    return profile.value;
  }

  async function init() {
    const { data } = await supabase.auth.getSession();
    user.value = data.session?.user ?? null;
    if (user.value) {
      await loadProfile(user.value.id);
    }
    loading.value = false;

    supabase.auth.onAuthStateChange((_event, session) => {
      (async () => {
        user.value = session?.user ?? null;
        if (session?.user) {
          await loadProfile(session.user.id);
        } else {
          profile.value = null;
        }
      })();
    });
  }

  async function signIn(email: string, password: string) {
    const { data, error } = await supabase.auth.signInWithPassword({ email, password });
    if (error) throw error;
    user.value = data.user;
    await loadProfile(data.user.id);
    return profile.value;
  }

  async function signOut() {
    await supabase.auth.signOut();
    user.value = null;
    profile.value = null;
    navigateTo('/login');
  }

  return { user, profile, loading, init, signIn, signOut };
}
