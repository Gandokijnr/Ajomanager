<template>
  <div class="min-h-screen bg-slate-50">
    <header class="bg-white border-b border-slate-200 sticky top-0 z-40">
      <div class="max-w-6xl mx-auto px-4 py-3 flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between sm:gap-4">
        <div class="flex min-w-0 flex-col gap-2 sm:flex-row sm:items-center sm:gap-6">
          <div class="flex items-center gap-2 shrink-0">
            <div class="w-8 h-8 rounded-lg bg-emerald-600 flex items-center justify-center">
              <span class="text-white text-sm font-bold">A</span>
            </div>
            <span class="font-bold text-slate-900 hidden sm:block">Ajo Manager</span>
          </div>
          <nav aria-label="Admin sections" class="flex w-full gap-1 overflow-x-auto pb-1 sm:w-auto sm:overflow-visible sm:pb-0">
            <button
              v-for="tab in tabs"
              :key="tab.id"
              class="shrink-0 whitespace-nowrap rounded-lg px-2.5 py-2 text-sm font-medium transition-colors sm:px-3"
              :class="activeTab === tab.id ? 'bg-emerald-50 text-emerald-700' : 'text-slate-600 hover:bg-slate-100'"
              @click="activeTab = tab.id"
            >
              {{ tab.label }}
              <span
                v-if="(tab.id === 'payments' && pendingCount > 0) || (tab.id === 'loans' && pendingLoanCount > 0)"
                class="ml-1.5 inline-flex items-center rounded-full bg-amber-100 px-2 py-0.5 text-xs font-medium text-amber-800"
              >{{ tab.id === 'loans' ? pendingLoanCount : pendingCount }}</span>
            </button>
          </nav>
        </div>
        <div class="flex self-end items-center gap-2.5 shrink-0 sm:self-auto sm:gap-3">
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
            <p class="text-xs text-slate-500">Payout per turn</p>
            <p class="text-2xl font-bold text-emerald-700 mt-1">{{ currentCycle ? formatNaira(currentCycle.payout_amount) : 'Not set' }}</p>
          </div>
          <div class="bg-white rounded-xl border border-slate-200 p-5">
            <p class="text-xs text-slate-500">Pending payments</p>
            <p class="text-2xl font-bold text-amber-600 mt-1">{{ pendingCount }}</p>
          </div>
          <div class="bg-white rounded-xl border border-slate-200 p-5">
            <p class="text-xs text-slate-500">Next to pack</p>
            <p class="text-lg font-bold text-slate-900 mt-1">{{ currentTurn?.member_name || (currentCycle?.status === 'completed' ? 'Cycle complete' : 'Not set') }}</p>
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
                  <th class="px-5 py-3 font-medium">Total contributed</th>
                  <th class="px-5 py-3 font-medium">Payout turn</th>
                  <th class="px-5 py-3 font-medium">Status</th>
                </tr>
              </thead>
              <tbody class="divide-y divide-slate-100">
                <tr v-for="m in members" :key="m.id">
                  <td class="px-5 py-3 font-medium text-slate-900">{{ m.full_name }}</td>
                  <td class="px-5 py-3 text-emerald-700 font-medium">{{ formatNaira(memberPaid(m.id)) }}</td>
                  <td class="px-5 py-3 text-slate-600">{{ memberTurnStatus(m.id) }}</td>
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

      <!-- AJO ROTATION -->
      <section v-if="activeTab === 'rotation'" class="space-y-4">
        <div v-if="currentCycle && !showCycleForm" class="space-y-4">
          <div class="bg-white rounded-xl border border-slate-200 p-5">
            <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-3">
              <div>
                <h2 class="font-semibold text-slate-900">Ajo payout cycle</h2>
                <p class="text-sm text-slate-500 mt-1">
                  {{ currentCycle.frequency === 'monthly' ? 'Monthly' : 'Yearly' }} turns · started {{ formatDate(currentCycle.starts_on) }}
                </p>
              </div>
              <div class="text-left sm:text-right">
                <p class="text-xs text-slate-500">Payout for each turn</p>
                <p class="text-xl font-bold text-emerald-700">{{ formatNaira(currentCycle.payout_amount) }}</p>
              </div>
            </div>
          </div>

          <div v-if="currentCycle.status === 'active' && currentTurn" class="bg-white rounded-xl border border-slate-200 p-5 space-y-4">
            <div>
              <p class="text-xs font-medium uppercase tracking-wide text-emerald-700">Next to pack · turn {{ currentTurn.position }}</p>
              <h3 class="text-xl font-bold text-slate-900 mt-1">{{ currentTurn.member_name }}</h3>
              <p class="text-sm text-slate-500">Scheduled {{ formatDate(currentTurn.payout_date) }}</p>
            </div>
            <div>
              <div class="flex flex-col gap-1 text-sm mb-1 sm:flex-row sm:justify-between">
                <span class="text-slate-600">Confirmed for this turn</span>
                <span class="font-semibold text-slate-900 break-words">{{ formatNaira(turnCollected(currentTurn.id)) }} / {{ formatNaira(currentCycle.payout_amount) }}</span>
              </div>
              <div class="h-2 rounded-full bg-slate-100 overflow-hidden">
                <div class="h-full bg-emerald-500" :style="{ width: `${turnProgress(currentTurn.id)}%` }"></div>
              </div>
            </div>
            <p v-if="payoutError" class="text-sm text-red-600">{{ payoutError }}</p>
            <button
              class="rounded-lg bg-emerald-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-emerald-700 disabled:opacity-50"
              :disabled="payoutBusy || turnCollected(currentTurn.id) < Number(currentCycle.payout_amount)"
              @click="markPayoutSent(currentTurn)"
            >
              {{ payoutBusy ? 'Saving…' : 'Mark payout sent' }}
            </button>
            <p v-if="turnCollected(currentTurn.id) < Number(currentCycle.payout_amount)" class="text-xs text-slate-500">
              The confirmed contributions for this turn must reach the payout amount first.
            </p>
          </div>
          <div v-else-if="currentCycle.status === 'completed'" class="rounded-xl border border-emerald-200 bg-emerald-50 p-5 text-sm text-emerald-900">
            All members have packed their turn in this cycle. Start another cycle when the group is ready.
          </div>

          <div class="bg-white rounded-xl border border-slate-200 overflow-hidden">
            <div class="px-5 py-4 border-b border-slate-200">
              <h3 class="font-semibold text-slate-900">Payout order</h3>
            </div>
            <ol class="divide-y divide-slate-100">
              <li v-for="turn in turns" :key="turn.id" class="px-5 py-3 flex items-center gap-3">
                <span class="w-8 h-8 rounded-full bg-slate-100 flex items-center justify-center text-sm font-semibold text-slate-700">{{ turn.position }}</span>
                <div class="min-w-0 flex-1">
                  <p class="font-medium text-slate-900">{{ turn.member_name }}</p>
                  <p class="text-xs text-slate-500">{{ formatDate(turn.payout_date) }}</p>
                </div>
                <span class="rounded-full px-2.5 py-1 text-xs font-medium" :class="turn.status === 'paid' ? 'bg-emerald-100 text-emerald-800' : turn.id === currentTurn?.id ? 'bg-amber-100 text-amber-800' : 'bg-slate-100 text-slate-600'">
                  {{ turn.status === 'paid' ? 'Packed' : turn.id === currentTurn?.id ? 'Next' : 'Waiting' }}
                </span>
              </li>
            </ol>
          </div>

          <button
            v-if="currentCycle.status === 'completed'"
            class="rounded-lg border border-emerald-300 px-4 py-2.5 text-sm font-medium text-emerald-800 hover:bg-emerald-50"
            @click="showCycleForm = true"
          >
            Set up next cycle
          </button>
        </div>

        <div v-else class="bg-white rounded-xl border border-slate-200 p-5 space-y-5">
          <div>
            <h2 class="font-semibold text-slate-900">Set up an Ajo cycle</h2>
            <p class="text-sm text-slate-500 mt-1">Set the payout each member receives, choose the cadence, and arrange the turn order.</p>
          </div>
          <div class="grid sm:grid-cols-3 gap-3">
            <label class="block text-sm font-medium text-slate-700">
              Payout per turn (₦)
              <input :value="cycleForm.payout_amount" type="text" inputmode="decimal" class="input mt-1" placeholder="2,000,000" @input="setCycleAmount" />
            </label>
            <label class="block text-sm font-medium text-slate-700">
              Frequency
              <select v-model="cycleForm.frequency" class="input mt-1">
                <option value="monthly">Monthly</option>
                <option value="yearly">Yearly</option>
              </select>
            </label>
            <label class="block text-sm font-medium text-slate-700">
              First payout date
              <input v-model="cycleForm.starts_on" type="date" class="input mt-1" />
            </label>
          </div>
          <div>
            <h3 class="text-sm font-semibold text-slate-900">Arrange members</h3>
            <p class="text-xs text-slate-500 mt-1">Every active member must have one turn. Use the arrows to set the order.</p>
            <div v-if="orderedMembers.length" class="mt-3 divide-y divide-slate-100 rounded-lg border border-slate-200">
              <div v-for="(member, index) in orderedMembers" :key="member.id" class="px-3 py-2 flex items-center gap-3">
                <span class="w-7 text-center text-sm font-semibold text-slate-500">{{ index + 1 }}</span>
                <span class="flex-1 text-sm font-medium text-slate-900">{{ member.full_name }}</span>
                <button type="button" class="rounded border border-slate-300 px-2 py-1 text-xs disabled:opacity-40" :disabled="index === 0" aria-label="Move up" @click="movePayoutMember(index, -1)">↑</button>
                <button type="button" class="rounded border border-slate-300 px-2 py-1 text-xs disabled:opacity-40" :disabled="index === orderedMembers.length - 1" aria-label="Move down" @click="movePayoutMember(index, 1)">↓</button>
              </div>
            </div>
            <p v-else class="mt-3 text-sm text-slate-500">Add at least one active member before setting up the payout order.</p>
          </div>
          <p v-if="cycleError" class="text-sm text-red-600">{{ cycleError }}</p>
          <button class="rounded-lg bg-emerald-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-emerald-700 disabled:opacity-50" :disabled="cycleBusy || orderedMembers.length === 0" @click="startCycle">
            {{ cycleBusy ? 'Creating cycle…' : 'Start Ajo cycle' }}
          </button>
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
                  <p class="text-xs text-slate-500 mt-0.5">{{ m.phone }} · {{ formatNaira(memberPaid(m.id)) }} contributed</p>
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
                <p class="text-xs text-slate-500">Total contributed</p>
                <p class="font-bold text-emerald-700">{{ formatNaira(memberPaid(selectedMember.id)) }}</p>
              </div>
              <div class="rounded-xl bg-slate-50 border border-slate-200 p-3">
                <p class="text-xs text-slate-500">Payout turn</p>
                <p class="font-bold text-slate-900">{{ memberTurnStatus(selectedMember.id) }}</p>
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

      <!-- LOANS -->
      <section v-if="activeTab === 'loans'" class="space-y-4">
        <div class="bg-white rounded-xl border border-slate-200 overflow-hidden">
          <div class="px-5 py-4 border-b border-slate-200">
            <h2 class="font-semibold text-slate-900">Loan applications</h2>
            <p class="text-sm text-slate-500 mt-1">Review each request and record when an approved loan is paid out.</p>
          </div>
          <div v-if="loanApplications.length === 0" class="px-5 py-10 text-center text-sm text-slate-500">No loan applications yet.</div>
          <ul v-else class="divide-y divide-slate-100">
            <li v-for="application in loanApplications" :key="application.id" class="px-5 py-4 space-y-3">
              <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-2">
                <div>
                  <p class="font-semibold text-slate-900">{{ memberName(application.member_id) }}</p>
                  <p class="text-xs text-slate-500">Applied {{ formatDate(application.created_at) }} · {{ application.term_months }} months at {{ application.monthly_interest_rate }}% monthly (simple)</p>
                </div>
                <span class="self-start rounded-full px-2.5 py-1 text-xs font-medium" :class="loanStatusClass(application.status)">{{ loanStatusLabel(application.status) }}</span>
              </div>
              <div class="grid grid-cols-2 sm:grid-cols-4 gap-2 text-sm">
                <div class="min-w-0 rounded-lg bg-slate-50 p-2"><p class="text-xs text-slate-500">Principal</p><p class="font-semibold break-words">{{ formatNaira(application.principal) }}</p></div>
                <div class="min-w-0 rounded-lg bg-slate-50 p-2"><p class="text-xs text-slate-500">Interest</p><p class="font-semibold break-words">{{ formatNaira(application.interest_amount) }}</p></div>
                <div class="min-w-0 rounded-lg bg-slate-50 p-2"><p class="text-xs text-slate-500">Total repayment</p><p class="font-semibold break-words">{{ formatNaira(application.total_repayment) }}</p></div>
                <div class="min-w-0 rounded-lg bg-slate-50 p-2"><p class="text-xs text-slate-500">Monthly payment</p><p class="font-semibold break-words">{{ formatNaira(application.monthly_installment) }}</p></div>
              </div>
              <p v-if="application.member_note" class="text-sm text-slate-600">Member note: {{ application.member_note }}</p>
              <p v-if="application.admin_note" class="text-sm text-slate-600">Admin note: {{ application.admin_note }}</p>
              <p v-if="loanError" class="text-sm text-red-600">{{ loanError }}</p>
              <div v-if="application.status === 'pending'" class="flex gap-2">
                <button class="rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium text-white hover:bg-emerald-700 disabled:opacity-50" :disabled="loanBusy" @click="reviewLoan(application, 'approved')">Approve</button>
                <button class="rounded-lg border border-red-200 px-4 py-2 text-sm font-medium text-red-700 hover:bg-red-50 disabled:opacity-50" :disabled="loanBusy" @click="reviewLoan(application, 'declined')">Decline</button>
              </div>
              <button v-else-if="application.status === 'approved'" class="rounded-lg bg-slate-900 px-4 py-2 text-sm font-medium text-white hover:bg-slate-800 disabled:opacity-50" :disabled="loanBusy" @click="markLoanDisbursed(application)">
                {{ loanBusy ? 'Saving…' : 'Mark loan paid out' }}
              </button>
            </li>
          </ul>
        </div>
      </section>

      <!-- SETTINGS -->
      <section v-if="activeTab === 'settings'" class="max-w-xl space-y-4">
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
        <div class="bg-white rounded-xl border border-slate-200 p-6">
          <h2 class="font-semibold text-slate-900 mb-1">Loan policy</h2>
          <p class="text-sm text-slate-500 mb-5">Interest is simple interest charged each month. Each application saves the current rate and selected term.</p>
          <form class="space-y-4" @submit.prevent="saveLoanSettings">
            <label class="block text-sm font-medium text-slate-700">
              Monthly interest rate (%)
              <input v-model="loanSettingsForm.monthly_interest_rate" type="number" min="0" max="100" step="0.01" required class="input mt-1" />
            </label>
            <label class="block text-sm font-medium text-slate-700">
              Allowed repayment terms (months, comma separated)
              <input v-model="loanSettingsForm.allowed_terms" type="text" required class="input mt-1" placeholder="1, 3, 6, 12" />
            </label>
            <p class="text-xs text-slate-500">Members choose one of these terms. Example: ₦100,000 at 10% monthly for 5 months means ₦50,000 interest and ₦150,000 total repayment.</p>
            <p v-if="loanSettingsError" class="text-sm text-red-600">{{ loanSettingsError }}</p>
            <p v-if="loanSettingsSaved" class="text-sm text-emerald-700">Loan policy saved.</p>
            <button type="submit" :disabled="loanSettingsBusy" class="rounded-lg bg-emerald-600 px-5 py-2.5 text-white font-medium hover:bg-emerald-700 disabled:opacity-50">
              {{ loanSettingsBusy ? 'Saving…' : 'Save loan policy' }}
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
          <div v-if="!editingMember">
            <label class="block text-sm font-medium text-slate-700 mb-1">Opening balance (₦)</label>
            <input :value="memberForm.opening_balance" type="text" inputmode="decimal" class="input" placeholder="0" @input="setMemberAmount" />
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
import { formatAmountInput, parseAmountInput } from '~/utils/amount-input';
import type { AjoCycle, AjoTurn, LoanApplication, LoanSettings, Profile, PaymentNotification, Contribution, GroupSettings } from '~/types';

definePageMeta({ middleware: 'auth' });

const supabase = useSupabase();
const { profile, signOut } = useAuth();

const tabs = [
  { id: 'overview', label: 'Overview' },
  { id: 'rotation', label: 'Ajo turns' },
  { id: 'members', label: 'Members' },
  { id: 'payments', label: 'Payments' },
  { id: 'loans', label: 'Loans' },
  { id: 'settings', label: 'Bank Details' },
] as const;
const activeTab = ref<(typeof tabs)[number]['id']>('overview');

const members = ref<Profile[]>([]);
const notifications = ref<PaymentNotification[]>([]);
const allContributions = ref<Contribution[]>([]);
const settings = ref<GroupSettings | null>(null);
const selectedMember = ref<Profile | null>(null);
const currentCycle = ref<AjoCycle | null>(null);
const turns = ref<AjoTurn[]>([]);
const loanSettings = ref<LoanSettings | null>(null);
const loanApplications = ref<LoanApplication[]>([]);
const orderedMemberIds = ref<string[]>([]);
const showCycleForm = ref(false);
const cycleBusy = ref(false);
const cycleError = ref('');
const payoutBusy = ref(false);
const payoutError = ref('');
const loanBusy = ref(false);
const loanError = ref('');
const loanSettingsBusy = ref(false);
const loanSettingsError = ref('');
const loanSettingsSaved = ref(false);

function todayInputDate() {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
}

const cycleForm = reactive({
  payout_amount: '2,000,000',
  frequency: 'monthly' as 'monthly' | 'yearly',
  starts_on: todayInputDate(),
});
const loanSettingsForm = reactive({ monthly_interest_rate: '10', allowed_terms: '1, 3, 6, 12' });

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
  opening_balance: '',
  status: 'active' as 'active' | 'inactive',
});

const adjustBusy = ref(false);
const adjustError = ref('');
const adjustForm = reactive({ amount: '', reason: '' });

function setMemberAmount(event: Event) {
  const input = event.target as HTMLInputElement;
  memberForm.opening_balance = formatAmountInput(input.value);
  input.value = memberForm.opening_balance;
}

function setAdjustAmount(event: Event) {
  const input = event.target as HTMLInputElement;
  adjustForm.amount = formatAmountInput(input.value);
  input.value = adjustForm.amount;
}

function setCycleAmount(event: Event) {
  const input = event.target as HTMLInputElement;
  cycleForm.payout_amount = formatAmountInput(input.value);
  input.value = cycleForm.payout_amount;
}

const orderedMembers = computed(() => orderedMemberIds.value
  .map((id) => members.value.find((member) => member.id === id))
  .filter((member): member is Profile => Boolean(member && member.status === 'active')));

const currentTurn = computed(() => turns.value.find((turn) => turn.status === 'queued') ?? null);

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
const pendingLoanCount = computed(() => loanApplications.value.filter((loan) => loan.status === 'pending').length);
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

function memberTurnStatus(memberId: string): string {
  const turn = turns.value.find((item) => item.member_id === memberId);
  if (!turn) return 'Not scheduled';
  if (turn.status === 'paid') return 'Packed';
  if (turn.id === currentTurn.value?.id) return 'Next in line';
  return `Turn ${turn.position}`;
}

function turnCollected(turnId: string): number {
  return allContributions.value
    .filter((contribution) => contribution.turn_id === turnId)
    .reduce((sum, contribution) => sum + Number(contribution.amount), 0);
}

function turnProgress(turnId: string): number {
  if (!currentCycle.value) return 0;
  return Math.min(100, turnCollected(turnId) / Number(currentCycle.value.payout_amount) * 100);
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

function loanStatusLabel(status: LoanApplication['status']) {
  return status === 'disbursed' ? 'Paid out' : status.charAt(0).toUpperCase() + status.slice(1);
}

function loanStatusClass(status: LoanApplication['status']) {
  if (status === 'approved' || status === 'disbursed') return 'bg-emerald-100 text-emerald-800';
  if (status === 'declined') return 'bg-red-100 text-red-800';
  return 'bg-amber-100 text-amber-800';
}

async function loadAll() {
  const [membersRes, notifRes, contribRes, settingsRes, cycleRes, loanSettingsRes, loanApplicationsRes] = await Promise.all([
    supabase.from('profiles').select('*').eq('role', 'member').order('created_at', { ascending: false }),
    supabase.from('payment_notifications').select('*').order('created_at', { ascending: false }),
    supabase.from('contributions').select('*').order('created_at', { ascending: false }),
    supabase.from('group_settings').select('*').eq('id', 1).maybeSingle(),
    supabase.from('ajo_cycles').select('*').order('created_at', { ascending: false }).limit(1).maybeSingle(),
    supabase.from('loan_settings').select('*').eq('id', 1).maybeSingle(),
    supabase.from('loan_applications').select('*').order('created_at', { ascending: false }),
  ]);
  if (!membersRes.error) members.value = (membersRes.data ?? []) as Profile[];
  if (!notifRes.error) notifications.value = (notifRes.data ?? []) as PaymentNotification[];
  if (!contribRes.error) allContributions.value = (contribRes.data ?? []) as Contribution[];
  currentCycle.value = !cycleRes.error && cycleRes.data ? cycleRes.data as AjoCycle : null;
  if (!loanSettingsRes.error && loanSettingsRes.data) {
    loanSettings.value = loanSettingsRes.data as LoanSettings;
    loanSettingsForm.monthly_interest_rate = String(loanSettings.value.monthly_interest_rate);
    loanSettingsForm.allowed_terms = loanSettings.value.allowed_terms_months.join(', ');
  }
  if (!loanApplicationsRes.error) loanApplications.value = (loanApplicationsRes.data ?? []) as LoanApplication[];
  if (currentCycle.value) {
    const turnsRes = await supabase.from('ajo_turns').select('*')
      .eq('cycle_id', currentCycle.value.id).order('position');
    turns.value = (turnsRes.data ?? []) as AjoTurn[];
  } else {
    turns.value = [];
  }

  if (!currentCycle.value || currentCycle.value.status === 'completed') {
    const activeIds = members.value.filter((member) => member.status === 'active').map((member) => member.id);
    const retained = orderedMemberIds.value.filter((id) => activeIds.includes(id));
    orderedMemberIds.value = [...retained, ...activeIds.filter((id) => !retained.includes(id))];
  }

  if (!settingsRes.error && settingsRes.data) {
    settings.value = settingsRes.data as GroupSettings;
    settingsForm.bank_name = settings.value.bank_name;
    settingsForm.account_name = settings.value.account_name;
    settingsForm.account_number = settings.value.account_number;
  }
}

function movePayoutMember(index: number, offset: -1 | 1) {
  const target = index + offset;
  if (target < 0 || target >= orderedMemberIds.value.length) return;
  const updated = [...orderedMemberIds.value];
  [updated[index], updated[target]] = [updated[target], updated[index]];
  orderedMemberIds.value = updated;
}

async function startCycle() {
  cycleError.value = '';
  const payoutAmount = parseAmountInput(cycleForm.payout_amount);
  const memberIds = orderedMembers.value.map((member) => member.id);
  if (!payoutAmount || payoutAmount <= 0) {
    cycleError.value = 'Enter a payout amount greater than zero.';
    return;
  }
  if (!cycleForm.starts_on) {
    cycleError.value = 'Choose the first payout date.';
    return;
  }
  if (memberIds.length === 0) {
    cycleError.value = 'Add at least one active member first.';
    return;
  }

  cycleBusy.value = true;
  const { error } = await supabase.rpc('start_ajo_cycle', {
    p_payout_amount: payoutAmount,
    p_frequency: cycleForm.frequency,
    p_starts_on: cycleForm.starts_on,
    p_member_ids: memberIds,
  });
  cycleBusy.value = false;
  if (error) {
    cycleError.value = error.message;
    return;
  }
  showCycleForm.value = false;
  await loadAll();
}

async function markPayoutSent(turn: AjoTurn) {
  if (!window.confirm(`Mark the ${formatNaira(currentCycle.value?.payout_amount ?? 0)} payout to ${turn.member_name} as sent?`)) return;
  payoutError.value = '';
  payoutBusy.value = true;
  const { error } = await supabase.rpc('mark_ajo_turn_paid', { p_turn_id: turn.id, p_admin_note: '' });
  payoutBusy.value = false;
  if (error) {
    payoutError.value = error.message;
    return;
  }
  await loadAll();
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
  memberForm.opening_balance = '';
  memberForm.status = m?.status ?? 'active';
  if (m) selectedMember.value = m;
  memberModal.value = true;
}

async function saveMember() {
  memberError.value = '';
  const openingBalance = parseAmountInput(memberForm.opening_balance) ?? 0;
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
    turn_id: currentTurn.value?.id ?? null,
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

async function saveLoanSettings() {
  loanSettingsError.value = '';
  loanSettingsSaved.value = false;
  const rate = Number(loanSettingsForm.monthly_interest_rate);
  const terms = loanSettingsForm.allowed_terms
    .split(',')
    .map((term) => Number(term.trim()));
  if (!Number.isFinite(rate) || rate < 0 || rate > 100) {
    loanSettingsError.value = 'Enter a monthly interest rate from 0 to 100.';
    return;
  }
  if (terms.length === 0 || terms.length > 24 || terms.some((term) => !Number.isInteger(term) || term < 1 || term > 120)) {
    loanSettingsError.value = 'Enter between 1 and 24 repayment terms, each from 1 to 120 months.';
    return;
  }
  const uniqueTerms = [...new Set(terms)].sort((a, b) => a - b);
  if (uniqueTerms.length !== terms.length) {
    loanSettingsError.value = 'Each repayment term must be unique.';
    return;
  }

  loanSettingsBusy.value = true;
  const { error } = await supabase.from('loan_settings').update({
    monthly_interest_rate: rate,
    allowed_terms_months: uniqueTerms,
    updated_at: new Date().toISOString(),
  }).eq('id', 1);
  loanSettingsBusy.value = false;
  if (error) {
    loanSettingsError.value = error.message;
    return;
  }
  loanSettingsSaved.value = true;
  await loadAll();
  setTimeout(() => (loanSettingsSaved.value = false), 3000);
}

async function reviewLoan(application: LoanApplication, decision: 'approved' | 'declined') {
  if (!window.confirm(`${decision === 'approved' ? 'Approve' : 'Decline'} ${memberName(application.member_id)}'s loan application?`)) return;
  loanError.value = '';
  loanBusy.value = true;
  const { error } = await supabase.rpc('review_loan_application', {
    p_application_id: application.id,
    p_decision: decision,
    p_admin_note: '',
  });
  loanBusy.value = false;
  if (error) {
    loanError.value = error.message;
    return;
  }
  await loadAll();
}

async function markLoanDisbursed(application: LoanApplication) {
  if (!window.confirm(`Record the approved ${formatNaira(application.principal)} loan for ${memberName(application.member_id)} as paid out?`)) return;
  loanError.value = '';
  loanBusy.value = true;
  const { error } = await supabase.rpc('mark_loan_disbursed', { p_application_id: application.id });
  loanBusy.value = false;
  if (error) {
    loanError.value = error.message;
    return;
  }
  await loadAll();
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
