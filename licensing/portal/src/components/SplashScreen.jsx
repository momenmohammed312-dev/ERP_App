import React from 'react';

export default function SplashScreen({ exiting = false }) {
  return (
    <div
      dir="rtl"
      className={`fixed inset-0 z-[100] flex flex-col items-center justify-center bg-gradient-to-br from-[#F8FAFC] via-[#EFF6FF] to-[#F8FAFC] font-['Cairo',sans-serif] overflow-hidden transition-all duration-300 ${
        exiting ? 'opacity-0 scale-[1.02] pointer-events-none' : 'opacity-100 scale-100'
      }`}
    >
      {/* Soft ambient background glows */}
      <div className="pointer-events-none absolute top-[-120px] right-[-100px] w-[420px] h-[420px] rounded-full bg-blue-400/12 blur-3xl" />
      <div className="pointer-events-none absolute bottom-[-120px] left-[-100px] w-[420px] h-[420px] rounded-full bg-sky-300/15 blur-3xl" />

      {/* Subtle orbital rings */}
      <div className="relative flex items-center justify-center w-64 h-64 sm:w-72 sm:h-72 mb-4">
        <div className="absolute inset-0 rounded-full border border-blue-200/60 animate-orbit-slow">
          <span className="absolute -top-1.5 left-1/2 -translate-x-1/2 w-3 h-3 rounded-full bg-blue-500/80 shadow-sm shadow-blue-400/60" />
        </div>
        <div className="absolute inset-6 rounded-full border border-dashed border-sky-300/70 animate-orbit-reverse">
          <span className="absolute -bottom-1 right-1/4 w-2 h-2 rounded-full bg-sky-500/80" />
          <span className="absolute top-1/3 -left-1 w-2 h-2 rounded-full bg-indigo-400/70" />
        </div>

        {/* Center Logo Lockup */}
        <div className="relative flex items-center gap-3 z-10">
          <div className="w-20 h-20 rounded-3xl overflow-hidden bg-white ring-4 ring-white border border-sky-200/80 shadow-lg shadow-blue-500/15 animate-splash-breathing">
            <img
              src="/madar_logo_light.png"
              alt="شعار مدار ERP"
              className="w-full h-full object-cover"
            />
          </div>
          <span className="text-slate-300 text-xl font-light select-none">×</span>
          <div className="w-14 h-14 rounded-2xl overflow-hidden bg-[#0A0A0A] ring-4 ring-white border border-slate-200/80 shadow-md flex items-center justify-center">
            <img
              src="/mo2_logo.svg"
              alt="MO2 Development"
              className="w-full h-full object-contain"
            />
          </div>
        </div>
      </div>

      {/* Brand Text */}
      <div className="text-center space-y-1.5 px-6">
        <h1 className="text-2xl sm:text-3xl font-extrabold text-slate-900 tracking-tight">
          مِدار ERP
        </h1>
        <p className="text-xs sm:text-sm font-semibold text-blue-700/80">
          بوابة التراخيص السحابية الهجينة
        </p>
      </div>

      {/* Thin Animated Progress Bar */}
      <div className="mt-8 w-56 sm:w-64 space-y-2.5 text-center">
        <div className="h-1.5 w-full rounded-full bg-blue-100 overflow-hidden relative">
          <div className="h-full w-2/5 rounded-full bg-gradient-to-l from-blue-600 via-sky-500 to-blue-500 animate-splash-bar" />
        </div>
        <p className="text-[11px] font-semibold text-slate-500">
          جاري تهيئة منظومة التراخيص...
        </p>
      </div>

      {/* Footer */}
      <div className="absolute bottom-6 inset-x-0 flex items-center justify-center gap-2 text-[11px] font-semibold text-slate-400" dir="ltr">
        <img src="/mo2_logo.svg" alt="MO2" className="w-4 h-4 rounded-md" />
        <span>Powered by MO2 Development</span>
      </div>
    </div>
  );
}
