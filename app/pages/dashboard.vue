<template>
  <div class="min-h-screen bg-slate-50">
    <header class="bg-white border-b border-slate-200">
      <div class="max-w-3xl mx-auto px-4 py-4 flex items-center justify-between">
        <div>
          <p class="text-xs text-slate-500">Welcome back</p>
          <h1 class="text-lg font-bold text-slate-900">{{ profile?.full_name }}</h1>
        </div>
        <button
          class="rounded-lg border border-slate-300 px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-100 transition-colors"
          @click="signOut"
        >
          Sign out
        </button>
      </div>
    </header>

    <main v-if="profile" class="max-w-3xl mx-auto px-4 py-6 space-y-6 pb-24">
      <!-- Account summary -->
      <section class="grid grid-cols-2 gap-3">
        <div class="bg-white rounded-xl border border-slate-200 p-4">
          <p class="text-xs text-slate-500">Total contributed</p>
          <p class="text-xl font-bold text-emerald-700 mt-1">{{ formatNaira(totalContributed) }}</p>
        </div>
        <div class="bg-white rounded-xl border border-slate-200 p-4">
          <p class="text-xs text-slate-500">Expected contribution</p>
          <p class="text-xl font-bold text-slate-900 mt-1">{{ formatNaira(profile.contribution_amount) }}</p>
        </div>
        <div class="bg-white rounded-xl border border-slate-200 p-4">
          <p class="text-xs text-slate-500">Outstanding balance</p>
          <p class="text-xl font-bold text-red-600 mt-1">{{ formatNaira(outstanding) }}</p>
        </div>
        <div class="bg-white rounded-xl border border-slate-200 p-4">
          <p class="text-xs text-slate-500">Confirmed payments</p>
          <p class="text-xl font-bold text-slate-900 mt-1">{{ confirmedCount }}</p>
        </div>
      </section>

      <!-- Bank details + payment -->
      <section class="bg-white rounded-xl border border-slate-200 p-5">
        <h2 class="font-semibold text-slate-900 mb-3">Make a contribution</h2>
        <div class="rounded-xl bg-emerald-50 border border-emerald-200 p-4 space-y-2">
          <div class="flex justify-between text-sm">
            <span class="text-slate-600">Bank name</span>
            <span class="font-medium text-slate-900">{{ settings?.bank_name || 'Not set yet' }}</span>
          </div>
          <div class="flex justify-between text-sm">
            <span class="text-slate-600">Account name</span>
            <span class="font-medium text-slate-900">{{ settings?.account_name || 'Not set yet' }}</span>
          </div>
          <div class="flex justify-between items-center text-sm">
            <span class="text-slate-600">Account number</span>
            <span class="font-mono font-bold text-slate-900 tracking-wide">
              {{ settings?.account_number || '—' }}
            </span>
          </div>
          <button
            v-if="settings?.account_number"
            class="w-full mt-2 rounded-lg bg-emerald-600 px-4 py-2 text-white text-sm font-medium hover:bg-emerald-700 transition-colors"
            @click="copyAccount"
          >
            {{ copied ? 'Copied!' : 'Copy account number' }}
          </button>
        </div>

        <button
          class="mt-4 w-full rounded-lg bg-slate-900 px-4 py-3 text-white font-semibold hover:bg-slate-800 transition-colors"
          @click="showForm = true"
        >
          I&apos;ve Made Payment
        </button>
      </section>

      <!-- Payment history -->
      <section class="bg-white rounded-xl border border-slate-200 overflow-hidden">
        <div class="px-5 py-4 border-b border-slate-200">
          <h2 class="font-semibold text-slate-900">Payment history</h2>
        </div>
        <div v-if="notifications.length === 0" class="px-5 py-8 text-center text-sm text-slate-500">
          No payments submitted yet.
        </div>
        <ul v-else class="divide-y divide-slate-100">
          <li v-for="n in notifications" :key="n.id" class="px-5 py-4 flex items-center justify-between gap-3">
            <div>
              <p class="font-medium text-slate-900">{{ formatNaira(n.amount) }}</p>
              <p class="text-xs text-slate-500 mt-0.5">
                {{ formatDate(n.payment_date) }}
                <span v-if="n.reference"> · Ref: {{ n.reference }}</span>
              </p>
            </div>
            <span
              class="shrink-0 rounded-full px-2.5 py-1 text-xs font-medium"
              :class="{
                'bg-amber-100 text-amber-800': n.status === 'pending',
                'bg-emerald-100 text-emerald-800': n.status === 'confirmed',
                'bg-red-100 text-red-800': n.status === 'rejected',
              }"
            >
              {{ n.status.charAt(0).toUpperCase() + n.status.slice(1) }}
            </span>
          </li>
        </ul>
      </section>
    </main>

    <!-- Payment notification modal -->
    <div v-if="showForm" class="fixed inset-0 z-50 flex items-end sm:items-center justify-center bg-black/50 p-0 sm:p-4">
      <div class="bg-white w-full sm:max-w-md rounded-t-2xl sm:rounded-2xl p-6 max-h-[90vh] overflow-y-auto">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-semibold text-slate-900">Submit payment notification</h3>
          <button class="text-slate-400 hover:text-slate-600" @click="showForm = false">✕</button>
        </div>

        <form class="space-y-4" @submit.prevent="submitNotification">
          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Amount transferred (₦)</label>
            <input
              :value="form.amount"
              type="text"
              inputmode="decimal"
              required
              @input="setPaymentAmount"
              class="w-full rounded-lg border border-slate-300 px-3 py-2.5 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              placeholder="5,000"
            />
          </div>
          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Date of transfer</label>
            <input
              v-model="form.paymentDate"
              type="date"
              required
              class="w-full rounded-lg border border-slate-300 px-3 py-2.5 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
            />
          </div>
          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Transaction reference (optional)</label>
            <input
              v-model="form.reference"
              type="text"
              class="w-full rounded-lg border border-slate-300 px-3 py-2.5 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              placeholder="e.g. TRF-829304"
            />
          </div>
          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Payment receipt (optional)</label>
            <input
              type="file"
              accept="image/*,.pdf"
              class="w-full text-sm text-slate-700 file:mr-3 file:rounded-lg file:border-0 file:bg-slate-100 file:px-3 file:py-2 file:text-sm file:font-medium file:text-slate-700 hover:file:bg-slate-200"
              @change="onFileChange"
            />
          </div>

          <p v-if="formError" class="text-sm text-red-600 bg-red-50 border border-red-200 rounded-lg px-3 py-2">
            {{ formError }}
          </p>

          <button
            type="submit"
            :disabled="busy"
            class="w-full rounded-lg bg-emerald-600 px-4 py-2.5 text-white font-medium hover:bg-emerald-700 disabled:opacity-50 transition-colors"
          >
            {{ busy ? 'Submitting…' : 'Submit notification' }}
          </button>
        </form>
      </div>
    </div>

    <!-- Success banner -->
    <div
      v-if="submitted"
      class="fixed bottom-4 left-1/2 -translate-x-1/2 z-50 rounded-xl bg-emerald-600 text-white px-5 py-3 text-sm font-medium shadow-lg"
    >
      Payment submitted — awaiting admin confirmation.
    </div>
  </div>
</template>

<script setup lang="ts">
import type { PaymentNotification, GroupSettings } from '~/types';
import { formatAmountInput, parseAmountInput } from '~/utils/amount-input';

definePageMeta({ middleware: 'auth' });

const supabase = useSupabase();
const { profile, signOut } = useAuth();

const settings = ref<GroupSettings | null>(null);
const notifications = ref<PaymentNotification[]>([]);
const showForm = ref(false);
const busy = ref(false);
const formError = ref('');
const submitted = ref(false);
const copied = ref(false);
const form = reactive({ amount: '', paymentDate: '', reference: '', file: null as File | null });

function setPaymentAmount(event: Event) {
  const input = event.target as HTMLInputElement;
  form.amount = formatAmountInput(input.value);
  input.value = form.amount;
}

function onFileChange(e: Event) {
  const input = e.target as HTMLInputElement;
  form.file = input.files?.[0] ?? null;
}

const totalContributed = computed(
  () => (profile.value?.opening_balance ?? 0) +
    notifications.value.filter((n) => n.status === 'confirmed').reduce((s, n) => s + Number(n.amount), 0)
);
const confirmedCount = computed(() => notifications.value.filter((n) => n.status === 'confirmed').length);
const outstanding = computed(() =>
  Math.max((profile.value?.contribution_amount ?? 0) - totalContributed.value, 0)
);

onMounted(async () => {
  if (!profile.value) return;

  const [settingsRes, notifRes] = await Promise.all([
    supabase.from('group_settings').select('*').eq('id', 1).maybeSingle(),
    supabase
      .from('payment_notifications')
      .select('*')
      .eq('member_id', profile.value.id)
      .order('created_at', { ascending: false }),
  ]);

  if (!settingsRes.error) settings.value = settingsRes.data as GroupSettings;
  if (!notifRes.error) notifications.value = (notifRes.data ?? []) as PaymentNotification[];
});

async function copyAccount() {
  if (!settings.value?.account_number) return;
  try {
    await navigator.clipboard.writeText(settings.value.account_number);
    copied.value = true;
    setTimeout(() => (copied.value = false), 2000);
  } catch {
    formError.value = 'Could not copy. Please copy the number manually.';
  }
}

async function submitNotification() {
  if (!profile.value) return;
  formError.value = '';
  const amount = parseAmountInput(form.amount);
  if (amount == null || amount <= 0) {
    formError.value = 'Enter the amount you transferred.';
    return;
  }
  if (!form.paymentDate) {
    formError.value = 'Enter the date of your transfer.';
    return;
  }
  busy.value = true;
  let receiptPath = '';
  if (form.file) {
    const ext = form.file.name.includes('.') ? form.file.name.split('.').pop() : 'bin';
    receiptPath = `${profile.value.id}/${Date.now()}.${ext}`;
    const { error: uploadError } = await supabase.storage
      .from('receipts')
      .upload(receiptPath, form.file, { upsert: false });
    if (uploadError) {
      busy.value = false;
      formError.value = 'Could not upload the receipt: ' + uploadError.message;
      return;
    }
  }
  const { error } = await supabase.from('payment_notifications').insert({
    amount,
    payment_date: form.paymentDate,
    reference: form.reference.trim(),
    receipt_path: receiptPath,
  });
  busy.value = false;
  if (error) {
    formError.value = error.message;
    return;
  }
  const { data } = await supabase
    .from('payment_notifications')
    .select('*')
    .eq('member_id', profile.value.id)
    .order('created_at', { ascending: false });
  notifications.value = (data ?? []) as PaymentNotification[];
  showForm.value = false;
  submitted.value = true;
  form.amount = '';
  form.paymentDate = '';
  form.reference = '';
  form.file = null;
  setTimeout(() => (submitted.value = false), 4000);
}
</script>
