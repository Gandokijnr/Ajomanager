<template>
  <div class="min-h-screen bg-slate-50">
    <header class="bg-white border-b border-slate-200 sticky top-0 z-40">
      <div class="max-w-6xl mx-auto px-4 py-3 flex items-center justify-between gap-4">
        <div class="flex items-center gap-6">
          <div class="flex items-center gap-2">
            <div class="w-8 h-8 rounded-lg bg-emerald-600 flex items-center justify-center">
              <span class="text-white text-sm font-bold">A</span>
            </div>
            <span class="font-bold text-slate-900 hidden sm:block">Ajo Manager</span>
          </div>
          <nav class="flex gap-1">
            <button
              v-for="tab in tabs"
              :key="tab.id"
              class="rounded-lg px-3 py-2 text-sm font-medium transition-colors"
              :class="activeTab === tab.id ? 'bg-emerald-50 text-emerald-700' : 'text-slate-600 hover:bg-slate-100'"
              @click="activeTab = tab.id"
            >
              {{ tab.label }}
              <span
                v-if="tab.id === 'payments' && pendingCount > 0"
                class="ml-1.5 inline-flex items-center rounded-full bg-amber-100 px-2 py-0.5 text-xs font-medium text-amber-800"
              >{{ pendingCount }}</span>
            </button>
          </nav>
        </div>
        <div class="flex items-center gap-3 shrink-0">
          <div class="hidden sm:block text-right">
            <p class="text-sm font-semibold text-slate-900">{{ profile?.full_name }}</p>
            <p class="text-xs text-slate-500">{{ profile?.email || profile?.phone }}</p>
          </div>
          <div
            class="w-9 h-9 rounded-full bg-emerald-100 text-emerald-800 flex items-center justify-center text-sm font-semibold"
            :aria-label="`${profile?.full_name || 'Admin'} profile`"
            :title="profile?.full_name || 'Admin profile'"
          >
            {{ profile?.full_name?.trim().charAt(0).toUpperCase() || 'A' }}
          </div>
          <button
            class="rounded-lg border border-slate-300 px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-100 transition-colors"
            @click="signOut"
          >
            Sign out
          </button>
        </div>
      </div>
    </header>

    <main class="max-w-6xl mx-auto px-4 py-6 pb-24">
      <!-- OVERVIEW -->
      <section v-if="activeTab === 'overview'" class="space-y-6">
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-3">
          <div class="bg-white rounded-xl border border-slate-200 p-5">
            <p class="text-xs text-slate-500">Registered members</p>
            <p class="text-2xl font-bold text-slate-900 mt-1">{{ members.length }}</p>
          </div>
          <div class="bg-white rounded-xl border border-slate-200 p-5">
            <p class="text-xs text-slate-500">Total contributions</p>
            <p class="text-2xl font-bold text-emerald-700 mt-1">{{ formatNaira(totalCollected) }}</p>
          </div>
          <div class="bg-white rounded-xl border border-slate-200 p-5">
            <p class="text-xs text-slate-500">Pending payments</p>
            <p class="text-2xl font-bold text-amber-600 mt-1">{{ pendingCount }}</p>
          </div>
          <div class="bg-white rounded-xl border border-slate-200 p-5">
            <p class="text-xs text-slate-500">Outstanding (expected)</p>
            <p class="text-2xl font-bold text-red-600 mt-1">{{ formatNaira(totalOutstanding) }}</p>
          </div>
        </div>

        <div class="bg-white rounded-xl border border-slate-200 overflow-hidden">
          <div class="px-5 py-4 border-b border-slate-200">
            <h2 class="font-semibold text-slate-900">Members at a glance</h2>
          </div>
          <div class="overflow-x-auto">
            <table class="w-full text-sm">
              <thead>
                <tr class="text-left text-xs text-slate-500 border-b border-slate-200">
                  <th class="px-5 py-3 font-medium">Member</th>
                  <th class="px-5 py-3 font-medium">Expected</th>
                  <th class="px-5 py-3 font-medium">Paid</th>
                  <th class="px-5 py-3 font-medium">Outstanding</th>
                  <th class="px-5 py-3 font-medium">Status</th>
                </tr>
              </thead>
              <tbody class="divide-y divide-slate-100">
                <tr v-for="m in members" :key="m.id">
                  <td class="px-5 py-3 font-medium text-slate-900">{{ m.full_name }}</td>
                  <td class="px-5 py-3 text-slate-600">{{ formatNaira(m.contribution_amount) }}</td>
                  <td class="px-5 py-3 text-emerald-700 font-medium">{{ formatNaira(memberPaid(m.id)) }}</td>
                  <td class="px-5 py-3 text-red-600">{{ formatNaira(memberOutstanding(m)) }}</td>
                  <td class="px-5 py-3">
                    <span :class="m.status === 'active' ? 'text-emerald-700' : 'text-slate-400'" class="font-medium">
                      {{ m.status === 'active' ? 'Active' : 'Inactive' }}
                    </span>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      </section>

      <!-- MEMBERS -->
      <section v-if="activeTab === 'members'" class="space-y-4">
        <div class="flex flex-col sm:flex-row gap-3 sm:items-center sm:justify-between">
          <input
            v-model="memberSearch"
            type="search"
            placeholder="Search by name or phone number…"
            class="w-full sm:max-w-sm rounded-lg border border-slate-300 px-3 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
          />
          <button
            class="rounded-lg bg-emerald-600 px-4 py-2.5 text-white text-sm font-medium hover:bg-emerald-700 transition-colors shrink-0"
            @click="openMemberModal()"
          >
            + Add member
          </button>
        </div>

        <div class="bg-white rounded-xl border border-slate-200 overflow-hidden">
          <div v-if="filteredMembers.length === 0" class="px-5 py-10 text-center text-sm text-slate-500">
            No members found.
          </div>
          <ul v-else class="divide-y divide-slate-100">
            <li v-for="m in filteredMembers" :key="m.id">
              <button
                class="w-full px-5 py-4 flex items-center justify-between gap-3 hover:bg-slate-50 transition-colors text-left"
                @click="selectMember(m)"
              >
                <div>
                  <p class="font-medium text-slate-900">{{ m.full_name }}</p>
                  <p class="text-xs text-slate-500 mt-0.5">{{ m.phone }} · {{ formatNaira(m.contribution_amount) }} per cycle</p>
                </div>
                <div class="flex items-center gap-3 shrink-0">
                  <span
                    class="rounded-full px-2.5 py-1 text-xs font-medium"
                    :class="m.status === 'active' ? 'bg-emerald-100 text-emerald-800' : 'bg-slate-100 text-slate-600'"
                  >
                    {{ m.status === 'active' ? 'Active' : 'Inactive' }}
                  </span>
                  <span class="text-slate-400">›</span>
                </div>
              </button>
            </li>
          </ul>
        </div>

        <!-- Member detail drawer -->
        <div v-if="selectedMember" class="fixed inset-0 z-50 flex justify-end bg-black/50" @click.self="closeMemberDetail">
          <div class="bg-white w-full max-w-md h-full overflow-y-auto p-6 space-y-5">
            <div class="flex items-start justify-between">
              <div>
                <h3 class="text-lg font-bold text-slate-900">{{ selectedMember.full_name }}</h3>
                <p class="text-sm text-slate-500">{{ selectedMember.phone }}<span v-if="selectedMember.email"> · {{ selectedMember.email }}</span></p>
              </div>
              <button class="text-slate-400 hover:text-slate-600" @click="closeMemberDetail">✕</button>
            </div>

            <div class="grid grid-cols-2 gap-3">
              <div class="rounded-xl bg-slate-50 border border-slate-200 p-3">
                <p class="text-xs text-slate-500">Paid so far</p>
                <p class="font-bold text-emerald-700">{{ formatNaira(memberPaid(selectedMember.id)) }}</p>
              </div>
              <div class="rounded-xl bg-slate-50 border border-slate-200 p-3">
                <p class="text-xs text-slate-500">Outstanding</p>
                <p class="font-bold text-red-600">{{ formatNaira(memberOutstanding(selectedMember)) }}</p>
              </div>
            </div>

            <div class="flex gap-2">
              <button
                class="flex-1 rounded-lg border border-slate-300 px-3 py-2 text-sm font-medium text-slate-700 hover:bg-slate-100 transition-colors"
                @click="openMemberModal(selectedMember)"
              >
                Edit details
              </button>
              <button
                class="flex-1 rounded-lg border px-3 py-2 text-sm font-medium transition-colors"
                :class="selectedMember.status === 'active'
                  ? 'border-red-200 text-red-700 hover:bg-red-50'
                  : 'border-emerald-200 text-emerald-700 hover:bg-emerald-50'"
                @click="toggleMemberStatus(selectedMember)"
              >
                {{ selectedMember.status === 'active' ? 'Deactivate' : 'Activate' }}
              </button>
            </div>

            <section class="rounded-xl border border-slate-200 p-4 space-y-3">
              <div>
                <h4 class="text-sm font-semibold text-slate-900">Login access</h4>
                <p class="text-xs text-slate-500 mt-1">
                  Generate a temporary password for this member. This replaces their current password and is shown only once.
                </p>
              </div>
              <div v-if="temporaryCredentials?.memberId === selectedMember.id" class="rounded-lg bg-emerald-50 border border-emerald-200 p-3 text-sm">
                <p class="text-emerald-900">Email: <span class="font-mono">{{ selectedMember.email }}</span></p>
                <p class="text-emerald-900 break-all">Temporary password: <span class="font-mono select-all">{{ temporaryCredentials.password }}</span></p>
              </div>
              <p v-if="passwordResetError" class="text-sm text-red-600">{{ passwordResetError }}</p>
              <button
                type="button"
                :disabled="passwordResetBusy"
                class="w-full rounded-lg border border-emerald-300 px-3 py-2 text-sm font-medium text-emerald-800 hover:bg-emerald-50 disabled:opacity-50 transition-colors"
                @click="resetMemberPassword(selectedMember)"
              >
                {{ passwordResetBusy ? 'Generating…' : temporaryCredentials?.memberId === selectedMember.id ? 'Generate another password' : 'Generate temporary password' }}
              </button>
            </section>

            <div>
              <h4 class="text-sm font-semibold text-slate-900 mb-2">Contribution history</h4>
              <div v-if="contributionsFor(selectedMember.id).length === 0" class="text-sm text-slate-500 py-4 text-center">
                No recorded contributions yet.
              </div>
              <ul v-else class="space-y-2">
                <li
                  v-for="c in contributionsFor(selectedMember.id)"
                  :key="c.id"
                  class="rounded-lg border border-slate-200 px-3 py-2.5 flex items-center justify-between text-sm"
                >
                  <div>
                    <p class="font-medium text-slate-900">{{ formatNaira(c.amount) }}</p>
                    <p class="text-xs text-slate-500">{{ c.note }} · {{ formatDate(c.created_at) }}</p>
                  </div>
                  <span class="text-xs text-slate-400 capitalize">{{ c.type }}</span>
                </li>
              </ul>
            </div>

            <!-- Manual balance adjustment -->
            <form class="rounded-xl border border-slate-200 p-4 space-y-3" @submit.prevent="submitAdjustment">
              <h4 class="text-sm font-semibold text-slate-900">Adjust balance manually</h4>
              <input
                :value="adjustForm.amount"
                type="text"
                inputmode="decimal"
                @input="setAdjustAmount"
                placeholder="Amount (₦)"
                class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              />
              <input
                v-model="adjustForm.reason"
                type="text"
                placeholder="Reason for adjustment"
                class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              />
              <p v-if="adjustError" class="text-xs text-red-600">{{ adjustError }}</p>
              <button
                type="submit"
                :disabled="adjustBusy"
                class="w-full rounded-lg bg-slate-900 px-3 py-2 text-sm font-medium text-white hover:bg-slate-800 disabled:opacity-50 transition-colors"
              >
                {{ adjustBusy ? 'Saving…' : 'Record adjustment' }}
              </button>
            </form>
          </div>
        </div>
      </section>

      <!-- PAYMENTS -->
      <section v-if="activeTab === 'payments'" class="space-y-4">
        <div class="bg-white rounded-xl border border-slate-200 overflow-hidden">
          <div class="px-5 py-4 border-b border-slate-200">
            <h2 class="font-semibold text-slate-900">Payment notifications</h2>
          </div>
          <div v-if="notifications.length === 0" class="px-5 py-10 text-center text-sm text-slate-500">
            No payment notifications yet.
          </div>
          <ul v-else class="divide-y divide-slate-100">
            <li v-for="n in sortedNotifications" :key="n.id" class="px-5 py-4">
              <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
                <div>
                  <p class="font-medium text-slate-900">
                    {{ memberName(n.member_id) }}
                    <span class="font-normal text-slate-500">paid</span>
                    {{ formatNaira(n.amount) }}
                  </p>
                  <p class="text-xs text-slate-500 mt-0.5">
                    Transfer date: {{ formatDate(n.payment_date) }}
                    <span v-if="n.reference"> · Ref: {{ n.reference }}</span>
                  </p>
                  <p class="text-xs mt-0.5" :class="statusTextClass(n.status)">
                    {{ statusLabel(n.status) }}
                    <span v-if="n.reviewed_at"> · reviewed {{ formatDate(n.reviewed_at) }}</span>
                  </p>
                </div>
                <div v-if="n.status === 'pending'" class="flex gap-2 shrink-0">
                  <button
                    class="rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium text-white hover:bg-emerald-700 transition-colors"
                    @click="confirm(n)"
                  >
                    Confirm
                  </button>
                  <button
                    class="rounded-lg border border-red-200 px-4 py-2 text-sm font-medium text-red-700 hover:bg-red-50 transition-colors"
                    @click="reject(n)"
                  >
                    Reject
                  </button>
                </div>
              </div>
            </li>
          </ul>
        </div>
      </section>

      <!-- SETTINGS -->
      <section v-if="activeTab === 'settings'" class="max-w-xl">
        <div class="bg-white rounded-xl border border-slate-200 p-6">
          <h2 class="font-semibold text-slate-900 mb-1">Group bank account</h2>
          <p class="text-sm text-slate-500 mb-5">These details are shown to members on their dashboard.</p>
          <form class="space-y-4" @submit.prevent="saveSettings">
            <div>
              <label class="block text-sm font-medium text-slate-700 mb-1">Bank name</label>
              <input
                v-model="settingsForm.bank_name"
                type="text"
                required
                class="w-full rounded-lg border border-slate-300 px-3 py-2.5 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-slate-700 mb-1">Account name</label>
              <input
                v-model="settingsForm.account_name"
                type="text"
                required
                class="w-full rounded-lg border border-slate-300 px-3 py-2.5 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-slate-700 mb-1">Account number</label>
              <input
                v-model="settingsForm.account_number"
                type="text"
                required
                inputmode="numeric"
                class="w-full rounded-lg border border-slate-300 px-3 py-2.5 focus:outline-none focus:ring-2 focus:ring-emerald-500 focus:border-emerald-500"
              />
            </div>
            <p v-if="settingsError" class="text-sm text-red-600">{{ settingsError }}</p>
            <p v-if="settingsSaved" class="text-sm text-emerald-700">Bank details saved.</p>
            <button
              type="submit"
              :disabled="settingsBusy"
              class="rounded-lg bg-emerald-600 px-5 py-2.5 text-white font-medium hover:bg-emerald-700 disabled:opacity-50 transition-colors"
            >
              {{ settingsBusy ? 'Saving…' : 'Save bank details' }}
            </button>
          </form>
        </div>
      </section>
    </main>

    <!-- Add / edit member modal -->
    <div v-if="memberModal" class="fixed inset-0 z-50 flex items-end sm:items-center justify-center bg-black/50 p-0 sm:p-4">
      <div class="bg-white w-full sm:max-w-md rounded-t-2xl sm:rounded-2xl p-6 max-h-[90vh] overflow-y-auto">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-semibold text-slate-900">
            {{ editingMember ? 'Edit member' : 'Add new member' }}
          </h3>
          <button class="text-slate-400 hover:text-slate-600" @click="memberModal = false">✕</button>
        </div>

        <form class="space-y-4" @submit.prevent="saveMember">
          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Full name</label>
            <input v-model="memberForm.full_name" type="text" required class="input" />
          </div>
          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Phone number</label>
            <input v-model="memberForm.phone" type="tel" required class="input" placeholder="0803 000 0000" />
          </div>
          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Email (optional)</label>
            <input v-model="memberForm.email" type="email" class="input" placeholder="member@example.com" />
          </div>
          <div class="grid grid-cols-2 gap-3">
            <div>
              <label class="block text-sm font-medium text-slate-700 mb-1">Contribution amount (₦)</label>
              <input :value="memberForm.contribution_amount" type="text" inputmode="decimal" required class="input" placeholder="2,000" @input="setMemberAmount('contribution_amount', $event)" />
            </div>
            <div>
              <label class="block text-sm font-medium text-slate-700 mb-1">Opening balance (₦)</label>
              <input :value="memberForm.opening_balance" type="text" inputmode="decimal" class="input" placeholder="0" @input="setMemberAmount('opening_balance', $event)" />
            </div>
          </div>
          <p v-if="!editingMember" class="text-xs text-slate-500">
            Opening balance records contributions the member made before joining the platform. Leave 0 for new members.
          </p>
          <div>
            <label class="block text-sm font-medium text-slate-700 mb-1">Account status</label>
            <select v-model="memberForm.status" class="input">
              <option value="active">Active</option>
              <option value="inactive">Inactive</option>
            </select>
          </div>

          <div v-if="createdCredentials" class="rounded-xl bg-emerald-50 border border-emerald-200 p-4 text-sm">
            <p class="font-medium text-emerald-800 mb-1">Member account created. Share these login details:</p>
            <p class="text-emerald-900">Email: <span class="font-mono">{{ createdCredentials.email }}</span></p>
            <p class="text-emerald-900">Password: <span class="font-mono">{{ createdCredentials.password }}</span></p>
          </div>

          <p v-if="memberError" class="text-sm text-red-600 bg-red-50 border border-red-200 rounded-lg px-3 py-2">
            {{ memberError }}
          </p>

          <button
            type="submit"
            :disabled="memberBusy"
            class="w-full rounded-lg bg-emerald-600 px-4 py-2.5 text-white font-medium hover:bg-emerald-700 disabled:opacity-50 transition-colors"
          >
            {{ memberBusy ? 'Saving…' : editingMember ? 'Save changes' : 'Create member account' }}
          </button>
        </form>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { getFunctionErrorMessage } from '~/utils/function-error';
import { formatAmountInput, formatAmountValue, parseAmountInput } from '~/utils/amount-input';
import type { Profile, PaymentNotification, Contribution, GroupSettings } from '~/types';

definePageMeta({ middleware: 'auth' });

const supabase = useSupabase();
const { profile, signOut } = useAuth();

const tabs = [
  { id: 'overview', label: 'Overview' },
  { id: 'members', label: 'Members' },
  { id: 'payments', label: 'Payments' },
  { id: 'settings', label: 'Bank Details' },
] as const;
const activeTab = ref<(typeof tabs)[number]['id']>('overview');

const members = ref<Profile[]>([]);
const notifications = ref<PaymentNotification[]>([]);
const allContributions = ref<Contribution[]>([]);
const settings = ref<GroupSettings | null>(null);
const selectedMember = ref<Profile | null>(null);

const memberSearch = ref('');
const memberModal = ref(false);
const editingMember = ref<Profile | null>(null);
const memberBusy = ref(false);
const memberError = ref('');
const createdCredentials = ref<{ email: string; password: string } | null>(null);
const temporaryCredentials = ref<{ memberId: string; password: string } | null>(null);
const passwordResetBusy = ref(false);
const passwordResetError = ref('');
const memberForm = reactive({
  full_name: '',
  phone: '',
  email: '',
  contribution_amount: '',
  opening_balance: '',
  status: 'active' as 'active' | 'inactive',
});

const adjustBusy = ref(false);
const adjustError = ref('');
const adjustForm = reactive({ amount: '', reason: '' });

function setMemberAmount(field: 'contribution_amount' | 'opening_balance', event: Event) {
  const input = event.target as HTMLInputElement;
  memberForm[field] = formatAmountInput(input.value);
  input.value = memberForm[field];
}

function setAdjustAmount(event: Event) {
  const input = event.target as HTMLInputElement;
  adjustForm.amount = formatAmountInput(input.value);
  input.value = adjustForm.amount;
}

const settingsBusy = ref(false);
const settingsError = ref('');
const settingsSaved = ref(false);
const settingsForm = reactive({ bank_name: '', account_name: '', account_number: '' });

const filteredMembers = computed(() => {
  const q = memberSearch.value.trim().toLowerCase();
  if (!q) return members.value;
  return members.value.filter(
    (m) => m.full_name.toLowerCase().includes(q) || m.phone.toLowerCase().includes(q)
  );
});

const pendingCount = computed(() => notifications.value.filter((n) => n.status === 'pending').length);
const totalCollected = computed(() =>
  allContributions.value.reduce((s, c) => s + Number(c.amount), 0)
);
const totalOutstanding = computed(() =>
  members.value.reduce((s, m) => s + memberOutstanding(m), 0)
);
const sortedNotifications = computed(() => {
  const rank = { pending: 0, confirmed: 1, rejected: 2 } as const;
  return [...notifications.value].sort(
    (a, b) =>
      rank[a.status] - rank[b.status] ||
      new Date(b.created_at).getTime() - new Date(a.created_at).getTime()
  );
});

function memberPaid(memberId: string): number {
  return allContributions.value
    .filter((c) => c.member_id === memberId)
    .reduce((s, c) => s + Number(c.amount), 0);
}

function memberOutstanding(m: Profile): number {
  return Math.max(Number(m.contribution_amount) - memberPaid(m.id), 0);
}

function contributionsFor(memberId: string): Contribution[] {
  return allContributions.value
    .filter((c) => c.member_id === memberId)
    .sort((a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime());
}

function memberName(id: string): string {
  return members.value.find((m) => m.id === id)?.full_name ?? 'Unknown member';
}

function statusLabel(s: string) {
  return s === 'pending' ? 'Pending' : s === 'confirmed' ? 'Confirmed' : 'Rejected';
}

function statusTextClass(s: string) {
  return s === 'pending' ? 'text-amber-600' : s === 'confirmed' ? 'text-emerald-600' : 'text-red-600';
}

async function loadAll() {
  const [membersRes, notifRes, contribRes, settingsRes] = await Promise.all([
    supabase.from('profiles').select('*').eq('role', 'member').order('created_at', { ascending: false }),
    supabase.from('payment_notifications').select('*').order('created_at', { ascending: false }),
    supabase.from('contributions').select('*').order('created_at', { ascending: false }),
    supabase.from('group_settings').select('*').eq('id', 1).maybeSingle(),
  ]);
  if (!membersRes.error) members.value = (membersRes.data ?? []) as Profile[];
  if (!notifRes.error) notifications.value = (notifRes.data ?? []) as PaymentNotification[];
  if (!contribRes.error) allContributions.value = (contribRes.data ?? []) as Contribution[];
  if (!settingsRes.error && settingsRes.data) {
    settings.value = settingsRes.data as GroupSettings;
    settingsForm.bank_name = settings.value.bank_name;
    settingsForm.account_name = settings.value.account_name;
    settingsForm.account_number = settings.value.account_number;
  }
}

onMounted(loadAll);

function selectMember(member: Profile) {
  temporaryCredentials.value = null;
  passwordResetError.value = '';
  selectedMember.value = member;
}

function closeMemberDetail() {
  selectedMember.value = null;
  temporaryCredentials.value = null;
  passwordResetError.value = '';
}

async function resetMemberPassword(member: Profile) {
  if (!window.confirm(`Generate a new password for ${member.full_name}? This replaces their current password immediately.`)) {
    return;
  }

  passwordResetBusy.value = true;
  passwordResetError.value = '';
  temporaryCredentials.value = null;
  try {
    const { data, error } = await supabase.functions.invoke('reset-member-password', {
      body: { member_id: member.id },
    });
    if (error) throw new Error(error.message);
    if (data?.ok !== true || typeof data.password !== 'string') {
      throw new Error(data?.error || 'Could not reset the member password.');
    }
    temporaryCredentials.value = { memberId: member.id, password: data.password };
  } catch (e: unknown) {
    passwordResetError.value = e instanceof Error ? e.message : 'Could not reset the member password.';
  } finally {
    passwordResetBusy.value = false;
  }
}

function openMemberModal(m?: Profile) {
  editingMember.value = m ?? null;
  createdCredentials.value = null;
  memberError.value = '';
  memberForm.full_name = m?.full_name ?? '';
  memberForm.phone = m?.phone ?? '';
  memberForm.email = m?.email ?? '';
  memberForm.contribution_amount = formatAmountValue(m ? Number(m.contribution_amount) : null);
  memberForm.opening_balance = '';
  memberForm.status = m?.status ?? 'active';
  if (m) selectedMember.value = m;
  memberModal.value = true;
}

async function saveMember() {
  memberError.value = '';
  const contributionAmount = parseAmountInput(memberForm.contribution_amount);
  const openingBalance = parseAmountInput(memberForm.opening_balance) ?? 0;
  if (!contributionAmount || contributionAmount <= 0) {
    memberError.value = 'Enter a contribution amount greater than zero.';
    return;
  }
  if (openingBalance < 0) {
    memberError.value = 'Opening balance cannot be negative.';
    return;
  }
  memberBusy.value = true;

  if (editingMember.value) {
    const { error } = await supabase
      .from('profiles')
      .update({
        full_name: memberForm.full_name.trim(),
        phone: memberForm.phone.trim(),
        email: memberForm.email.trim() || null,
        contribution_amount: contributionAmount,
        status: memberForm.status,
      })
      .eq('id', editingMember.value.id);
    memberBusy.value = false;
    if (error) {
      memberError.value = error.message;
      return;
    }
    memberModal.value = false;
    await loadAll();
    return;
  }

  const { data, error } = await supabase.functions.invoke('create-account', {
    body: {
      full_name: memberForm.full_name.trim(),
      phone: memberForm.phone.trim(),
      email: memberForm.email.trim(),
      contribution_amount: contributionAmount,
      opening_balance: openingBalance,
      status: memberForm.status,
      role: 'member',
      password: null,
    },
  });
  memberBusy.value = false;
  if (error) {
    memberError.value = await getFunctionErrorMessage(
      error,
      'Could not create the member account. Check the email and phone number.',
    );
    return;
  }
  if (data && data.ok === false) {
    memberError.value = data.error || 'Could not create the member account.';
    return;
  }
  if (data && data.password) {
    createdCredentials.value = { email: data.email, password: data.password };
  } else {
    memberModal.value = false;
  }
  await loadAll();
}

async function toggleMemberStatus(m: Profile) {
  const next = m.status === 'active' ? 'inactive' : 'active';
  const { error } = await supabase.from('profiles').update({ status: next }).eq('id', m.id);
  if (error) return;
  if (selectedMember.value?.id === m.id) selectedMember.value.status = next;
  await loadAll();
}

async function submitAdjustment() {
  adjustError.value = '';
  const member = selectedMember.value;
  if (!member) return;
  const amount = parseAmountInput(adjustForm.amount);
  if (amount == null || amount === 0) {
    adjustError.value = 'Enter an adjustment amount.';
    return;
  }
  if (!adjustForm.reason.trim()) {
    adjustError.value = 'A reason is required for every adjustment.';
    return;
  }
  adjustBusy.value = true;
  const { error } = await supabase.from('contributions').insert({
    member_id: member.id,
    amount,
    type: 'adjustment',
    note: adjustForm.reason.trim(),
    created_by: profile.value?.id,
  });
  adjustBusy.value = false;
  if (error) {
    adjustError.value = error.message;
    return;
  }
  adjustForm.amount = '';
  adjustForm.reason = '';
  await loadAll();
}

async function confirm(n: PaymentNotification) {
  const { error } = await supabase.rpc('confirm_payment', {
    notification_id: n.id,
    admin_note: `Confirmed payment of ${Number(n.amount)} by ${memberName(n.member_id)}`,
  });
  if (error) return;
  await loadAll();
}

async function reject(n: PaymentNotification) {
  const { error } = await supabase.rpc('reject_payment', { notification_id: n.id });
  if (error) return;
  await loadAll();
}

async function saveSettings() {
  settingsError.value = '';
  settingsSaved.value = false;
  settingsBusy.value = true;
  const { error } = await supabase
    .from('group_settings')
    .update({
      bank_name: settingsForm.bank_name.trim(),
      account_name: settingsForm.account_name.trim(),
      account_number: settingsForm.account_number.trim(),
      updated_at: new Date().toISOString(),
    })
    .eq('id', 1);
  settingsBusy.value = false;
  if (error) {
    settingsError.value = error.message;
    return;
  }
  settingsSaved.value = true;
  setTimeout(() => (settingsSaved.value = false), 3000);
}
</script>

<style>
.input {
  width: 100%;
  border-radius: 0.5rem;
  border: 1px solid #cbd5e1;
  padding: 0.625rem 0.75rem;
  font-size: 0.875rem;
  color: #0f172a;
}
.input:focus {
  outline: none;
  box-shadow: 0 0 0 2px #10b981;
  border-color: #10b981;
}
</style>
