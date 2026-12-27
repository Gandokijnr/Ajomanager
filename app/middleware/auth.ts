export default defineNuxtRouteMiddleware(async (to) => {
  const { user, profile, loading, init } = useAuth();
  if (loading.value) await init();

  const isLoginPage = to.path === '/login';
  const isAdminRegistrationPage = to.path === '/admin/register';
  const isAuthPage = isLoginPage || isAdminRegistrationPage;
  const destination = profile.value?.role === 'admin' ? '/admin' : '/dashboard';

  // A valid session must have an active profile. useAuth discards sessions
  // that are missing a profile or belong to an inactive account.
  if (user.value && (!profile.value || profile.value.status !== 'active')) {
    return navigateTo('/login', { replace: true });
  }

  if (!user.value && !isAuthPage) {
    return navigateTo('/login', { replace: true });
  }

  if (user.value && profile.value) {
    if (isLoginPage || to.path === '/') {
      return navigateTo(destination, { replace: true });
    }

    if (isAdminRegistrationPage) {
      // The registration function allows active admins to invite another
      // admin. Keep this page available to them; members stay in their area.
      if (profile.value.role !== 'admin') {
        return navigateTo('/dashboard', { replace: true });
      }
      return;
    }

    if (to.path.startsWith('/admin') && profile.value.role !== 'admin') {
      return navigateTo('/dashboard', { replace: true });
    }

    if (to.path.startsWith('/dashboard') && profile.value.role !== 'member') {
      return navigateTo('/admin', { replace: true });
    }
  }
});
