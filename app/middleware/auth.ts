export default defineNuxtRouteMiddleware(async (to) => {
  const { user, profile, loading, init } = useAuth();
  if (loading.value) {
    await init();
  }

  const isAuthPage = to.path === '/login' || to.path === '/admin/register';

  if (!user.value && !isAuthPage) {
    return navigateTo('/login');
  }

  if (user.value && to.path === '/login') {
    return navigateTo(profile.value?.role === 'admin' ? '/admin' : '/dashboard');
  }

  if (user.value && !profile.value && loading.value === false) {
    // Profile still missing (e.g. auth user without profile row): block.
    if (to.path !== '/login') {
      return navigateTo('/login');
    }
  }

  if (user.value && profile.value) {
    if (to.path.startsWith('/admin') && profile.value.role !== 'admin') {
      return navigateTo('/dashboard');
    }
    if (to.path.startsWith('/dashboard') && profile.value.role === 'admin') {
      return navigateTo('/admin');
    }
  }
});
