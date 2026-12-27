<template>
  <div class="min-h-screen bg-slate-50 flex items-center justify-center px-4 py-8">
    <div class="w-full max-w-md">
      <div class="text-center mb-8">
        <div class="inline-flex items-center justify-center w-14 h-14 rounded-2xl bg-emerald-600 mb-4">
          <span class="text-white text-2xl font-bold">A</span>
        </div>
        <h1 class="text-2xl font-bold text-slate-900 tracking-tight">Admin registration</h1>
        <p class="text-sm text-slate-500 mt-1">Create an administrator account</p>
      </div>

      <div class="bg-white rounded-2xl shadow-sm border border-slate-200 p-6 sm:p-8">
        <form class="space-y-4" @submit.prevent="submit">
          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Full name</label>
            <input
              v-model="form.fullName"
              type="text"
              required
              autocomplete="name"
              class="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-slate-900 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              placeholder="Your full name"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Phone number</label>
            <input
              v-model="form.phone"
              type="tel"
              autocomplete="tel"
              class="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-slate-900 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              placeholder="0803 000 0000"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Email</label>
            <input
              v-model="form.email"
              type="email"
              required
              autocomplete="email"
              class="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-slate-900 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              placeholder="you@example.com"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Password</label>
            <input
              v-model="form.password"
              type="password"
              required
              minlength="8"
              autocomplete="new-password"
              class="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-slate-900 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              placeholder="At least 8 characters"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Admin invite code</label>
            <input
              v-model="form.inviteCode"
              type="password"
              required
              autocomplete="one-time-code"
              class="w-full rounded-lg border border-slate-300 px-3 py-2.5 text-slate-900 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              placeholder="Enter the private invite code"
            />
          </div>

          <p v-if="error" class="text-sm text-red-600 bg-red-50 border border-red-200 rounded-lg px-3 py-2">
            {{ error }}
          </p>

          <button
            type="submit"
            :disabled="busy"
            class="w-full rounded-lg bg-emerald-600 px-4 py-2.5 text-white font-medium hover:bg-emerald-700 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:ring-offset-2 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
          >
            {{ busy ? 'Please wait…' : 'Create admin account' }}
          </button>
        </form>
      </div>

      <p class="text-center text-xs text-slate-400 mt-6">
        Registration requires a valid invite code.
      </p>
    </div>
  </div>
</template>

<script setup lang="ts">
definePageMeta({ middleware: 'auth' });
useHead({ meta: [{ name: 'robots', content: 'noindex,nofollow,noarchive' }] });

const supabase = useSupabase();
const { user, signIn } = useAuth();
const form = reactive({ fullName: '', phone: '', email: '', password: '', inviteCode: '' });
const error = ref('');
const busy = ref(false);

async function submit() {
  error.value = '';
  busy.value = true;
  try {
    const { data, error: functionError } = await supabase.functions.invoke('create-account', {
      body: {
        full_name: form.fullName,
        phone: form.phone,
        email: form.email,
        password: form.password,
        role: 'admin',
        invite_code: form.inviteCode,
      },
    });
    if (functionError) throw new Error(functionError.message);
    if (data?.ok !== true) {
      throw new Error(data?.error || 'Could not create the admin account');
    }

    if (!user.value) {
      await signIn(form.email, form.password);
    }
    await navigateTo('/admin');
  } catch (e: unknown) {
    error.value = e instanceof Error ? e.message : 'Something went wrong. Please try again.';
  } finally {
    busy.value = false;
  }
}
</script>
