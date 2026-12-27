<script setup lang="ts">
const installEvent = ref<Event | null>(null)
const isOnline = ref(true)
const isInstalled = ref(false)
const dismissed = ref(false)
const isIos = ref(false)

const canInstall = computed(() => !!installEvent.value && !isInstalled.value && !dismissed.value)
const showInstallHelp = computed(() => isIos.value && !isInstalled.value && !dismissed.value)

onMounted(() => {
  const standalone = window.matchMedia('(display-mode: standalone)').matches
    || (window.navigator as Navigator & { standalone?: boolean }).standalone === true
  isInstalled.value = standalone
  isOnline.value = navigator.onLine
  isIos.value = /iphone|ipad|ipod/i.test(navigator.userAgent)

  const savedDismissal = localStorage.getItem('ajo-pwa-prompt-dismissed')
  dismissed.value = savedDismissal === 'yes'

  window.addEventListener('beforeinstallprompt', onBeforeInstallPrompt)
  window.addEventListener('appinstalled', onInstalled)
  window.addEventListener('online', onOnline)
  window.addEventListener('offline', onOffline)
})

onBeforeUnmount(() => {
  window.removeEventListener('beforeinstallprompt', onBeforeInstallPrompt)
  window.removeEventListener('appinstalled', onInstalled)
  window.removeEventListener('online', onOnline)
  window.removeEventListener('offline', onOffline)
})

function onBeforeInstallPrompt(event: Event) {
  event.preventDefault()
  installEvent.value = event
}

function onInstalled() {
  isInstalled.value = true
  installEvent.value = null
}

function onOnline() {
  isOnline.value = true
}

function onOffline() {
  isOnline.value = false
}

async function installApp() {
  const event = installEvent.value as (Event & { prompt: () => Promise<void>; userChoice: Promise<{ outcome: string }> }) | null
  if (!event) return
  await event.prompt()
  const choice = await event.userChoice
  if (choice.outcome === 'accepted') installEvent.value = null
}

function dismissPrompt() {
  dismissed.value = true
  localStorage.setItem('ajo-pwa-prompt-dismissed', 'yes')
}
</script>

<template>
  <div v-if="!isOnline || canInstall || showInstallHelp" class="fixed inset-x-3 bottom-3 z-50 mx-auto flex max-w-lg items-center gap-3 rounded-xl border border-slate-200 bg-white p-3 shadow-lg sm:bottom-5">
    <div class="min-w-0 flex-1">
      <p v-if="!isOnline" class="text-sm font-semibold text-slate-900">You’re offline</p>
      <p v-else class="text-sm font-semibold text-slate-900">Install Ajo Manager</p>
      <p class="text-xs text-slate-600">{{ !isOnline ? 'Reconnect to load account and contribution updates.' : showInstallHelp && !canInstall ? 'Tap Share, then “Add to Home Screen” to install.' : 'Keep it handy on your device for quick access.' }}</p>
    </div>
    <button v-if="canInstall" type="button" class="shrink-0 rounded-lg bg-emerald-600 px-3 py-2 text-sm font-semibold text-white hover:bg-emerald-700" @click="installApp">Install</button>
    <button v-if="canInstall" type="button" aria-label="Dismiss install prompt" class="shrink-0 rounded-lg px-2 py-2 text-slate-500 hover:bg-slate-100" @click="dismissPrompt">✕</button>
  </div>
</template>
