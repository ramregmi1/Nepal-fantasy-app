<script setup>
import {router} from '@inertiajs/vue3'
defineProps({staff:Object,configured:Boolean,error:String})
</script>
<template>
<main class="min-h-screen bg-[#f6f6ef] text-[#103c32] grid lg:grid-cols-[54%_1fr]">
  <section class="relative overflow-hidden bg-[#093e35] text-white flex flex-col justify-between p-9 lg:p-16 min-h-80">
    <svg class="absolute inset-0 h-full w-full" viewBox="0 0 600 800" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
      <circle cx="434" cy="275" r="105" fill="#efff88"/>
      <path fill="#61977d" d="M0 440L120 300 180 350 315 145 487 379 600 244V800H0"/>
      <path fill="#edf5de" d="M230 274L315 145 422 290 343 238 332 269 303 217 275 260 270 244Z"/>
      <path fill="#216757" d="M0 410L155 360 260 460 410 320 600 444V800H0"/>
      <path fill="#0a493d" d="M0 390L340 483 600 356V800H0"/>
      <g fill="none" stroke="#adcc9a" stroke-width="2" opacity=".65" transform="translate(315 575) rotate(-14) scale(1.6 .75)">
        <rect x="-235" y="-140" width="470" height="280"/><path d="M0 -140V140M-235 -80H-165V80H-235M235 -80H165V80H235"/><circle r="50"/>
      </g>
    </svg>
    <div class="relative font-black tracking-tight text-2xl"><span class="text-[#efff88]">◢</span> Nepal Fantasy</div>
    <div class="relative uppercase text-xs tracking-[.22em]">Football &nbsp; / &nbsp; Nepal</div>
  </section>
  <section class="flex items-center justify-center px-7 py-14">
    <div class="w-full max-w-sm">
      <p class="uppercase text-xs font-bold tracking-[.2em] text-[#437466]">Staff portal</p>
      <h1 class="mt-5 text-5xl font-semibold tracking-tight">{{staff ? 'Welcome, '+staff.name : 'Staff sign-in'}}</h1>
      <template v-if="staff">
        <p class="my-7 capitalize">Role · {{staff.role}}</p>
        <a v-if="staff.role==='admin'" href="/horizon" class="block underline mb-6">Queue dashboard ↗</a>
        <button @click="router.post('/logout')">Sign out</button>
      </template>
      <template v-else>
        <p class="my-6 leading-7">Use the Google account approved by your Nepal Fantasy administrator.</p>
        <a v-if="configured" class="signin" href="/auth/google">Continue with Google <span>→</span></a>
        <p v-else class="rounded-xl bg-[#e5ebe0] p-5 text-sm">Google sign-in is awaiting configuration. Contact your administrator for access.</p>
        <a v-if="$page.props.demoAvailable" href="/demo" class="block mt-5 underline">Explore sample dashboard →</a>
        <p role="alert" class="mt-3 text-red-800">{{error}}</p>
      </template>
    </div>
  </section>
</main>
</template>
