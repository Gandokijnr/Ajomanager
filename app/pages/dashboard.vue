<template>
  <div class="min-h-screen bg-slate-50">
    <header class="bg-white border-b border-slate-200">
      <div class="max-w-3xl mx-auto px-4 py-4 flex items-center justify-between gap-3">
        <div class="min-w-0">
          <p class="text-xs text-slate-500">Welcome back</p>
          <h1 class="truncate text-lg font-bold text-slate-900">{{ profile?.full_name }}</h1>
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
          <p class="text-xs text-slate-500">Payout per turn</p>
          <p class="text-xl font-bold text-slate-900 mt-1">{{ currentCycle ? formatNaira(currentCycle.payout_amount) : 'Not set' }}</p>
        </div>
        <div class="bg-white rounded-xl border border-slate-200 p-4">
          <p class="text-xs text-slate-500">Confirmed payments</p>
          <p class="text-xl font-bold text-slate-900 mt-1">{{ confirmedCount }}</p>
        </div>
      </section>

      <section class="bg-white rounded-xl border border-slate-200 p-5 space-y-4">
        <div>
          <h2 class="font-semibold text-slate-900">Apply for a loan</h2>
          <p v-if="loanSettings" class="text-sm text-slate-500 mt-1">{{ loanSettings.monthly_interest_rate }}% simple interest per month. An admin reviews every application.</p>
          <p v-else class="text-sm text-slate-500 mt-1">Loan applications are not available until the admin configures a loan policy.</p>
        </div>
        <div v-if="loanSettings" class="space-y-3">
          <label class="block text-sm font-medium text-slate-700">
            Amount requested (₦)
            <input :value="loanForm.principal" type="text" inputmode="decimal" class="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2.5 text-slate-900 focus:outline-none focus:ring-2 focus:ring-emerald-500" placeholder="100,000" @input="setLoanPrincipal" />
          </label>
          <label class="block text-sm font-medium text-slate-700">
            Repayment term
            <select v-model.number="loanForm.term_months" class="mt-1 w-full rounded-lg border border-slate-300 px-3 py-2.5 text-slate-900 focus:outline-none focus:ring-2 focus:ring-emerald-500">
              <option v-for="term in loanSettings.allowed_terms_months" :key="term" :value="term">{{ term }} {{ term === 1 ? 'month' : 'months' }}</option>
            </select>
          </label>
          <div v-if="loanPrincipalAmount > 0" class="rounded-lg bg-slate-50 p-3 space-y-1 text-sm">
            <div class="flex justify-between"><span class="text-slate-600">Principal</span><span>{{ formatNaira(loanPrincipalAmount) }}</span></div>
            <div class="flex justify-between"><span class="text-slate-600">Interest ({{ loanSettings.monthly_interest_rate }}% × {{ loanForm.term_months }} months)</span><span>{{ formatNaira(loanInterestAmount) }}</span></div>
            <div class="flex justify-between border-t border-slate-200 pt-2 font-semibold"><span>Total repayment</span><span>{{ formatNaira(loanTotalRepayment) }}</span></div>
            <div class="flex justify-between text-slate-600"><span>Monthly installment</span><span>{{ formatNaira(loanMonthlyInstallment) }}</span></div>
          </div>
          <p v-if="loanError" class="text-sm text-red-600">{{ loanError }}</p>
          <button class="rounded-lg bg-emerald-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-emerald-700 disabled:opacity-50" :disabled="loanBusy || loanPrincipalAmount <= 0 || loanSettings.allowed_terms_months.length === 0" @click="submitLoanApplication">
            {{ loanBusy ? 'Submitting…' : 'Submit loan application' }}
          </button>
        </div>
        <div v-if="loanApplications.length" class="border-t border-slate-200 pt-4 space-y-3">
          <h3 class="text-sm font-semibold text-slate-900">Your loan applications</h3>
          <article v-for="loan in loanApplications" :key="loan.id" class="rounded-lg border border-slate-200 p-3 space-y-2">
            <div class="flex items-center justify-between gap-2">
              <p class="font-medium text-slate-900">{{ formatNaira(loan.principal) }} · {{ loan.term_months }} months</p>
              <span class="rounded-full px-2.5 py-1 text-xs font-medium" :class="loan.status === 'declined' ? 'bg-red-100 text-red-800' : loan.status === 'pending' ? 'bg-amber-100 text-amber-800' : 'bg-emerald-100 text-emerald-800'">
                {{ loan.status === 'disbursed' ? 'Paid out' : loan.status.charAt(0).toUpperCase() + loan.status.slice(1) }}
              </span>
            </div>
            <p class="text-xs text-slate-500">{{ loan.monthly_interest_rate }}% monthly · interest {{ formatNaira(loan.interest_amount) }} · total {{ formatNaira(loan.total_repayment) }} · {{ formatNaira(loan.monthly_installment) }} per month</p>
            <p class="text-xs text-slate-500">Applied {{ formatDate(loan.created_at) }}</p>
          </article>
        </div>
      </section>

      <section class="bg-white rounded-xl border border-slate-200 overflow-hidden">
        <div class="px-5 py-4 border-b border-slate-200">
          <h2 class="font-semibold text-slate-900">Ajo payout order</h2>
          <p v-if="currentCycle" class="text-xs text-slate-500 mt-1">
            {{ currentCycle.frequency === 'monthly' ? 'Monthly' : 'Yearly' }} · {{ formatNaira(currentCycle.payout_amount) }} per turn
          </p>
        </div>
        <div v-if="!currentCycle" class="px-5 py-8 text-center text-sm text-slate-500">The admin has not set up a payout cycle yet.</div>
        <ol v-else class="divide-y divide-slate-100">
          <li v-for="turn in turns" :key="turn.id" class="px-5 py-3 flex items-center gap-3">
            <span class="w-8 h-8 rounded-full flex items-center justify-center text-sm font-semibold" :class="turn.member_id === profile.id ? 'bg-emerald-100 text-emerald-800' : 'bg-slate-100 text-slate-700'">{{ turn.position }}</span>
            <div class="min-w-0 flex-1">
              <p class="font-medium text-slate-900">{{ turn.member_name }}<span v-if="turn.member_id === profile.id" class="ml-1 text-xs text-emerald-700">(you)</span></p>
              <p class="text-xs text-slate-500">{{ formatDate(turn.payout_date) }}</p>
            </div>
            <span class="rounded-full px-2.5 py-1 text-xs font-medium" :class="turn.status === 'paid' ? 'bg-emerald-100 text-emerald-800' : turn.id === currentTurn?.id ? 'bg-amber-100 text-amber-800' : 'bg-slate-100 text-slate-600'">
              {{ turn.status === 'paid' ? 'Packed' : turn.id === currentTurn?.id ? 'Next' : 'Waiting' }}
            </span>
          </li>
        </ol>
        <div v-if="currentTurn" class="px-5 py-4 border-t border-slate-200 space-y-2">
          <div class="flex flex-col gap-1 text-sm sm:flex-row sm:justify-between">
            <span class="text-slate-600">Next to pack</span>
            <span class="font-semibold text-slate-900">{{ currentTurn.member_name }}</span>
          </div>
          <div class="flex flex-col gap-1 text-sm sm:flex-row sm:justify-between">
            <span class="text-slate-600">Confirmed toward this turn</span>
            <span class="font-semibold text-slate-900 break-words">{{ formatNaira(currentTurnCollected) }} / {{ formatNaira(currentCycle?.payout_amount ?? 0) }}</span>
          </div>
          <p v-if="myCurrentTurnContribution > 0" class="text-xs text-slate-500">Your contribution to this turn: {{ formatNaira(myCurrentTurnContribution) }}</p>
        </div>
      </section>

      <section class="bg-white rounded-xl border border-slate-200 overflow-hidden">
        <div class="px-5 py-4 border-b border-slate-200">
          <h2 class="font-semibold text-slate-900">Your contribution record</h2>
        </div>
        <div v-if="contributions.length === 0" class="px-5 py-8 text-center text-sm text-slate-500">No confirmed contributions recorded yet.</div>
        <ul v-else class="divide-y divide-slate-100">
          <li v-for="contribution in contributions" :key="contribution.id" class="px-5 py-3 flex items-center justify-between gap-3">
            <div>
              <p class="font-medium text-slate-900">{{ contribution.note || contribution.type }}</p>
              <p class="text-xs text-slate-500">{{ formatDate(contribution.created_at) }}</p>
            </div>
            <span class="font-semibold text-emerald-700">{{ formatNaira(contribution.amount) }}</span>
          </li>
        </ul>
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
          :disabled="!currentTurn || currentCycle?.status !== 'active'"
          class="mt-4 w-full rounded-lg bg-slate-900 px-4 py-3 text-white font-semibold hover:bg-slate-800 transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
          @click="showForm = true"
        >
          {{ currentTurn && currentCycle?.status === 'active' ? "I've Made Payment" : 'Payments unavailable until the admin starts a cycle' }}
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
import type { AjoCycle, AjoTurn, Contribution, LoanApplication, LoanSettings, PaymentNotification, GroupSettings } from '~/types';
import { formatAmountInput, parseAmountInput } from '~/utils/amount-input';

definePageMeta({ middleware: 'auth' });

const supabase = useSupabase();
const { profile, signOut } = useAuth();

const settings = ref<GroupSettings | null>(null);
const notifications = ref<PaymentNotification[]>([]);
const contributions = ref<Contribution[]>([]);
const currentCycle = ref<AjoCycle | null>(null);
const turns = ref<AjoTurn[]>([]);
const currentTurnCollected = ref(0);
const loanSettings = ref<LoanSettings | null>(null);
const loanApplications = ref<LoanApplication[]>([]);
const loanForm = reactive({ principal: '', term_months: 0 });
const loanBusy = ref(false);
const loanError = ref('');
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

function setLoanPrincipal(event: Event) {
  const input = event.target as HTMLInputElement;
  loanForm.principal = formatAmountInput(input.value);
  input.value = loanForm.principal;
}

function onFileChange(e: Event) {
  const input = e.target as HTMLInputElement;
  form.file = input.files?.[0] ?? null;
}

const totalContributed = computed(() => contributions.value.reduce((sum, item) => sum + Number(item.amount), 0));
const confirmedCount = computed(() => notifications.value.filter((n) => n.status === 'confirmed').length);
const currentTurn = computed(() => turns.value.find((turn) => turn.status === 'queued') ?? null);
const loanPrincipalAmount = computed(() => parseAmountInput(loanForm.principal) ?? 0);
const loanInterestAmount = computed(() => Math.round(loanPrincipalAmount.value * (Number(loanSettings.value?.monthly_interest_rate ?? 0) / 100) * loanForm.term_months * 100) / 100);
const loanTotalRepayment = computed(() => loanPrincipalAmount.value + loanInterestAmount.value);
const loanMonthlyInstallment = computed(() => loanForm.term_months > 0
  ? Math.round(loanTotalRepayment.value / loanForm.term_months * 100) / 100
  : 0);
const myCurrentTurnContribution = computed(() => {
  if (!currentTurn.value || !profile.value) return 0;
  return contributions.value
    .filter((item) => item.turn_id === currentTurn.value?.id && item.member_id === profile.value?.id)
    .reduce((sum, item) => sum + Number(item.amount), 0);
});

onMounted(async () => {
  if (!profile.value) return;

  const [settingsRes, notifRes, contributionsRes, cycleRes, loanSettingsRes, loanApplicationsRes] = await Promise.all([
    supabase.from('group_settings').select('*').eq('id', 1).maybeSingle(),
    supabase
      .from('payment_notifications')
      .select('*')
      .eq('member_id', profile.value.id)
      .order('created_at', { ascending: false }),
    supabase.from('contributions').select('*').eq('member_id', profile.value.id).order('created_at', { ascending: false }),
    supabase.from('ajo_cycles').select('*').order('created_at', { ascending: false }).limit(1).maybeSingle(),
    supabase.from('loan_settings').select('*').eq('id', 1).maybeSingle(),
    supabase.from('loan_applications').select('*').eq('member_id', profile.value.id).order('created_at', { ascending: false }),
  ]);

  if (!settingsRes.error) settings.value = settingsRes.data as GroupSettings;
  if (!notifRes.error) notifications.value = (notifRes.data ?? []) as PaymentNotification[];
  if (!contributionsRes.error) contributions.value = (contributionsRes.data ?? []) as Contribution[];
  if (!loanSettingsRes.error && loanSettingsRes.data) {
    loanSettings.value = loanSettingsRes.data as LoanSettings;
    loanForm.term_months = loanSettings.value.allowed_terms_months[0] ?? 0;
  }
  if (!loanApplicationsRes.error) loanApplications.value = (loanApplicationsRes.data ?? []) as LoanApplication[];
  if (!cycleRes.error && cycleRes.data) {
    currentCycle.value = cycleRes.data as AjoCycle;
    const turnsRes = await supabase.from('ajo_turns').select('*')
      .eq('cycle_id', currentCycle.value.id).order('position');
    if (!turnsRes.error) turns.value = (turnsRes.data ?? []) as AjoTurn[];
    const next = turns.value.find((turn) => turn.status === 'queued');
    if (next) {
      const { data } = await supabase.rpc('get_ajo_turn_progress', { p_turn_id: next.id });
      currentTurnCollected.value = Number(data ?? 0);
    }
  }
});

async function submitLoanApplication() {
  loanError.value = '';
  if (!loanSettings.value || loanPrincipalAmount.value <= 0) {
    loanError.value = 'Enter a loan amount greater than zero.';
    return;
  }
  if (!loanSettings.value.allowed_terms_months.includes(loanForm.term_months)) {
    loanError.value = 'Choose a repayment term set by the admin.';
    return;
  }

  loanBusy.value = true;
  const { error } = await supabase.rpc('apply_for_loan', {
    p_principal: loanPrincipalAmount.value,
    p_term_months: loanForm.term_months,
    p_member_note: '',
  });
  loanBusy.value = false;
  if (error) {
    loanError.value = error.message;
    return;
  }
  loanForm.principal = '';
  if (profile.value) {
    const { data } = await supabase.from('loan_applications').select('*')
      .eq('member_id', profile.value.id).order('created_at', { ascending: false });
    loanApplications.value = (data ?? []) as LoanApplication[];
  }
}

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
  if (!currentTurn.value || currentCycle.value?.status !== 'active') {
    formError.value = 'There is no active Ajo turn to contribute toward.';
    return;
  }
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
    turn_id: currentTurn.value?.id ?? null,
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
